function bounds = energy_word_boundaries(wavfile)
% The short-time energy detector from Detect_WordBoundary.m, as a function.
% Returns the detected boundary times in seconds.
[x, fs] = audioread(wavfile);
if size(x, 2) > 1, x = mean(x, 2); end
window_len = round(320 * fs / 44100);
window_shift = max(1, round(10 * fs / 44100));
num_windows = fix(length(x) / window_shift - window_len / window_shift);
energy = zeros(1, num_windows);
for i = 1:num_windows
  w = x(((i-1)*window_shift+1):(i*window_shift+window_len));
  energy(i) = sum(w .* w);
end
[b, a] = butter(1, 100 / fs);
smooth_energy = filter(b, a, energy);
speech = smooth_energy > 0.025 * max(smooth_energy);
nw = fix(length(speech) / 50);
for i = 1:nw
  if sum(speech(50*(i-1)+1:50*i)) > 1, speech(50*(i-1)+1:50*i) = 1; end
end
changes = abs([speech(2:end) - speech(1:end-1), 0]);
bounds = (find(changes > 0) - 1) * window_shift / fs;
end
