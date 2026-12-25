function [spans, info] = adaptive_word_boundaries(wavfile, words, tab, gmean, gstd)
% Place the words of a known sentence on a recording, in the order given.
%
%   words  cell array of words in the order they are spoken (the transcript)
%   spans  one row per word: [start end] in seconds
%
% Steps:
%   1. Short-time energy, smoothed, as in Detect_WordBoundary.m.
%   2. Silence threshold chosen for this recording: the threshold whose share of
%      speech frames is closest to (sum of mean word durations) / (recording length),
%      but never less than 6 dB above the noise floor (10th percentile of the energy).
%   3. Dynamic programming places each word as one stretch of frames. It penalises
%      silence inside a word, speech left outside all words, and word durations far
%      from the typical duration of that word. Pauses between words are allowed.
% Words missing from the duration table get the mean and standard deviation of all words.

hop = 0.005;        % seconds per step
w_dur = 3;          % weight of the duration penalty
margin_db = 6;      % threshold is at least this far above the noise floor

[x, fs] = audioread(wavfile);
if size(x, 2) > 1, x = mean(x, 2); end
T = length(x) / fs;

% 1. short-time energy (same window length and shift as Detect_WordBoundary.m, scaled to fs)
wl = round(320 * fs / 44100);
sh = max(1, round(10 * fs / 44100));
nw = fix(length(x) / sh - wl / sh);
idx = (0:nw-1)' * sh + (1:wl);
energy = sum(x(idx) .^ 2, 2);
[b, a] = butter(1, 100 / fs);
se = filter(b, a, energy);
t = (0:nw-1)' * sh / fs;

tg = (0:hop:T-1e-9)';
% linear interpolation, held flat outside the range of t (like numpy.interp)
seg = interp1(t, se, min(max(tg, t(1)), t(end)), 'linear');
k = max(1, round(0.020 / hop));
if k > 1, seg = moving_average_same(seg, k); end
db = 10 * log10(seg + 1e-12 * max(seg) + 1e-20);
db = db - max(db);
N = length(db);

% typical duration of each word
n = length(words);
mu = zeros(1, n); sd = zeros(1, n); known = false(1, n);
for i = 1:n
  w = normalize_word(words{i});
  j = find(strcmp(tab.word, w), 1);
  if isempty(j)
    mu(i) = gmean; sd(i) = gstd;
  else
    mu(i) = tab.mean(j); sd(i) = tab.std(j); known(i) = true;
  end
end

% 2. threshold for this recording
target = min(0.95, sum(mu) / T);
best = Inf; thr_ratio = -60;
for thr = -60:0.5:-1.5
  r = mean(db > thr);
  if abs(r - target) < best, best = abs(r - target); thr_ratio = thr; end
end
noise_floor = percentile_linear(db, 10);
thr = max(thr_ratio, noise_floor + margin_db);
speech = db > thr;

% 3. place the words
spans = dp_place_words(speech, mu, sd, hop, w_dur);
info.threshold_db = thr;
info.threshold_from_ratio = thr_ratio;
info.noise_floor_db = noise_floor;
info.known = known;
info.speech = speech;
info.hop = hop;
end

function y = moving_average_same(x, k)
% centred moving average, same length as x, zero outside (like numpy convolve 'same')
c = conv(x, ones(k, 1) / k, 'full');
start = floor((k - 1) / 2);
y = c(start + 1:start + length(x));
end

function v = percentile_linear(x, p)
% same definition as numpy.percentile with the default linear method
x = sort(x(:));
n = length(x);
pos = 1 + (n - 1) * p / 100;
lo = floor(pos); hi = ceil(pos);
v = x(lo) + (pos - lo) * (x(hi) - x(lo));
end

function w = normalize_word(w)
w = lower(w);
w = strrep(w, native2unicode([226 128 153], 'UTF-8'), '''');
w = regexprep(w, '[^a-z'']', '');
end

function spans = dp_place_words(speech, mu, sd, hop, w_dur)
N = length(speech);
n = length(mu);
sp = double(speech(:))';
Psp = [0, cumsum(sp)];          % Psp(k+1) = speech frames in 0..k-1
Psil = [0, cumsum(1 - sp)];
INF = 1e18;
cur = INF * ones(1, N + 1); cur(1) = 0;
bstart = zeros(n, N + 1); bprev = zeros(n, N + 1);
maxdur = round(1.5 / hop);
mind = max(1, round(0.03 / hop));
frames = 0:N;
for i = 1:n
  % for each start s, the best end p <= s of the previous word
  val = cur - Psp;                   % gap cost from p to s is Psp(s) - Psp(p)
  val(cur >= INF) = INF;
  run_best = cummin(val);
  cand = -ones(1, N + 1);
  cand(val <= run_best & val < INF) = frames(val <= run_best & val < INF);
  run_arg = cummax(cand);            % earliest p on ties
  ok = run_best < INF;
  bestp_cost = INF * ones(1, N + 1); bestp_cost(ok) = run_best(ok) + Psp(ok);
  bestp = -ones(1, N + 1); bestp(ok) = run_arg(ok);

  m = mu(i); s_ = max(sd(i), 0.02);
  dmax = min(N, round(max(maxdur, 3 * m / hop)));
  A = bestp_cost - Psil;
  nxt = INF * ones(1, N + 1); bs = -ones(1, N + 1);
  % try durations from longest to shortest, so smaller starts are tried first and kept on ties
  for d = dmax:-1:mind
    e = d:N;                          % end frame
    s = e - d;                        % start frame
    c = A(s + 1) + Psil(e + 1) + w_dur * ((d * hop - m) / s_) ^ 2;
    c(bestp_cost(s + 1) >= INF) = INF;
    upd = c < nxt(e + 1);
    nxt(e(upd) + 1) = c(upd);
    bs(e(upd) + 1) = s(upd);
  end
  bp = -ones(1, N + 1);
  has = bs >= 0;
  bp(has) = bestp(bs(has) + 1);
  bstart(i, :) = bs; bprev(i, :) = bp;
  cur = nxt;
end
final = cur + (Psp(N + 1) - Psp);
[~, e] = min(final); e = e - 1;
spans = zeros(n, 2);
for i = n:-1:1
  s = bstart(i, e + 1); p = bprev(i, e + 1);
  spans(i, :) = [s * hop, e * hop];
  e = p;
end
end
