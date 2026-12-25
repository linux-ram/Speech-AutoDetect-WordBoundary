function [spans, info] = pace_adaptive_word_boundaries(wavfile, words, tab, gmean, gstd)
% Pace-adaptive scaling: place the words of a known sentence on a recording,
% in the order given, learning how fast the speaker talks from the recording itself.
%
%   words  cell array of words in the order they are spoken (the transcript)
%   spans  one row per word: [start end] in seconds
%
% It starts from duration scaling (adaptive_word_boundaries.m) and adds two things:
%   - Word edges are rewarded when they fall at a dip in the short-time energy.
%     The word durations decide which dips are gaps between words, and the dips
%     set the exact time.
%   - The speaker's pace is estimated from the current placement: for the words
%     in each phrase (speech between long silences), the time from the start of the
%     first word to the end of the last word, minus gaps longer than 0.3 s between
%     words, divided by their usual durations. The usual durations are scaled by
%     this pace and the words are placed again. This is repeated until the pace
%     settles, at most 5 times.
% Long silences (at least 0.5 s within 5 dB of the noise floor) are left out when
% the silence threshold is set, so a long pause does not raise it.

hop = 0.005;        % seconds per step
w_dur = 3;          % weight of the duration penalty
w_dip = 5;          % weight of the dip reward
margin_db = 6;      % threshold is at least this far above the noise floor
max_gap = 0.3;      % gaps between words longer than this are treated as pauses
prior = 2;          % the pace estimate is pulled toward 1 as if by this many words at pace 1

[x, fs] = audioread(wavfile);
if size(x, 2) > 1, x = mean(x, 2); end
T = length(x) / fs;

% short-time energy, smoothed, as in adaptive_word_boundaries.m
wl = round(320 * fs / 44100);
sh = max(1, round(10 * fs / 44100));
nw = fix(length(x) / sh - wl / sh);
idx = (0:nw-1)' * sh + (1:wl);
energy = sum(x(idx) .^ 2, 2);
[b, a] = butter(1, 100 / fs);
se = filter(b, a, energy);
t = (0:nw-1)' * sh / fs;
tg = (0:hop:T-1e-9)';
seg = interp1(t, se, min(max(tg, t(1)), t(end)), 'linear');
k = max(1, round(0.020 / hop));
if k > 1, seg = moving_average_same(seg, k); end
db = 10 * log10(seg + 1e-12 * max(seg) + 1e-20);
db = db - max(db);
db = db(:)';
N = length(db);
noise_floor = percentile_linear(db, 10);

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

% long silences and phrases
ls = false(1, N);
low = db <= noise_floor + 5;
d = diff([0, low, 0]);
st = find(d == 1); en = find(d == -1);
for r = 1:length(st)
  if (en(r) - st(r)) * hop >= 0.5, ls(st(r):en(r)-1) = true; end
end
active = T * (1 - mean(ls));
d = diff([0, ~ls, 0]);
ph = [find(d == 1); find(d == -1)];   % phrases as frames [start, end), 1-based start

dip = dip_depth(db, noise_floor, round(0.15 / hop), 20);

% first placement, pace 1
pace = 1;
[spans, thr] = place(db, ls, active, dip, mu, sd, pace, noise_floor, margin_db, hop, w_dur, w_dip);

% repeat: estimate the pace from the current placement, scale the durations,
% and place the words again, until the pace changes by less than 0.02,
% and at most 5 times
for it = 1:5
  tl = 0; tm = 0;
  grp = zeros(1, n);
  for i = 1:n
    mid = (spans(i, 1) + spans(i, 2)) / 2 / hop;   % frame position of the middle of the word
    for p = 1:size(ph, 2)
      if ph(1, p) - 2 <= mid && mid <= ph(2, p)
        grp(i) = p; break
      end
    end
  end
  for p = 1:size(ph, 2)
    ii = find(grp == p);
    if isempty(ii), continue; end
    L = spans(ii(end), 2) - spans(ii(1), 1);
    for q = 1:length(ii)-1
      g = spans(ii(q+1), 1) - spans(ii(q), 2);
      if g > max_gap, L = L - (g - max_gap); end
    end
    tl = tl + L; tm = tm + sum(mu(ii));
  end
  new_pace = 1;
  if tm > 0
    raw = tl / tm;
    new_pace = (raw * n + prior) / (n + prior);
  end
  new_pace = min(max(new_pace, 0.6), 2.0);

  done = abs(new_pace - pace) < 0.02;
  pace = new_pace;
  [spans, thr] = place(db, ls, active, dip, mu, sd, pace, noise_floor, margin_db, hop, w_dur, w_dip);
  if done, break; end
end

info.threshold_db = thr;
info.noise_floor_db = noise_floor;
info.pace = pace;
info.known = known;
end

function [spans, thr] = place(db, ls, active, dip, mu, sd, pace, noise_floor, margin_db, hop, w_dur, w_dip)
target = min(0.95, sum(mu * pace) / active);
d = db(~ls);
best = Inf; thr_ratio = -60;
for thr = -60:0.5:-1.5
  r = mean(d > thr);
  if abs(r - target) < best, best = abs(r - target); thr_ratio = thr; end
end
thr = max(thr_ratio, noise_floor + margin_db);
spans = dp_place_words(db > thr, mu * pace, sd * pace, hop, w_dur, dip, w_dip);
end

function depth = dip_depth(db, nf, w, cap_db)
% depth of a local dip, relative to the lower of the highest levels within w frames
% before and after; only the part above the noise floor counts
N = length(db);
depth = zeros(1, N);
for i = 1:N
  left = max(db(max(1, i - w):i));
  right = max(db(i:min(N, i + w)));
  top = min(left, right);
  dd = top - db(i);
  if dd <= 0, continue; end
  dd = max(0, top - max(db(i), nf));
  depth(i) = min(dd, cap_db);
end
depth = depth / cap_db;
end

function y = moving_average_same(x, k)
c = conv(x, ones(k, 1) / k, 'full');
start = floor((k - 1) / 2);
y = c(start + 1:start + length(x));
end

function v = percentile_linear(x, p)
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

function spans = dp_place_words(speech, mu, sd, hop, w_dur, dip, w_dip)
N = length(speech);
n = length(mu);
sp = double(speech(:))';
Psp = [0, cumsum(sp)];
Psil = [0, cumsum(1 - sp)];
SC = [dip, dip(end)];           % SC(k+1) is the dip depth at frame k
INF = 1e18;
cur = INF * ones(1, N + 1); cur(1) = 0;
bstart = zeros(n, N + 1); bprev = zeros(n, N + 1);
maxdur = round(1.5 / hop);
mind = max(1, round(0.03 / hop));
frames = 0:N;
for i = 1:n
  val = cur - Psp;
  val(cur >= INF) = INF;
  run_best = cummin(val);
  cand = -ones(1, N + 1);
  cand(val <= run_best & val < INF) = frames(val <= run_best & val < INF);
  run_arg = cummax(cand);
  ok = run_best < INF;
  bestp_cost = INF * ones(1, N + 1); bestp_cost(ok) = run_best(ok) + Psp(ok);
  bestp = -ones(1, N + 1); bestp(ok) = run_arg(ok);

  m = mu(i); s_ = max(sd(i), 0.02);
  dmax = min(N, round(max(maxdur, 3 * m / hop)));
  A = bestp_cost - Psil;
  nxt = INF * ones(1, N + 1); bs = -ones(1, N + 1);
  for dd = dmax:-1:mind
    e = dd:N;
    s = e - dd;
    c = A(s + 1) + Psil(e + 1) + w_dur * ((dd * hop - m) / s_) ^ 2 - w_dip * (SC(s + 1) + SC(e + 1));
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
