% Small checks for duration scaling and pace-adaptive scaling.
if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
[tab, gmean, gstd] = read_word_durations('word_durations.csv');
fails = 0;

% the duration table has the expected words and counts
i = find(strcmp(tab.word, 'once'));
if tab.count(i) == 7085, printf('pass: once is in the table 7085 times\n'); else, printf('FAIL: once is in the table 7085 times\n'); fails = fails + 1; end
if ~any(strcmp(tab.word, 'clothesline')), printf('pass: clothesline is not in the table\n'); else, printf('FAIL: clothesline is not in the table\n'); fails = fails + 1; end

% the energy-only function gives the same boundaries as Detect_WordBoundary.m
b1 = energy_word_boundaries('BT_06_F_B_f_v01_s01_r.wav');
b2 = energy_word_boundaries('sraa_mgamaiy_v24_s30.wav');
if length(b1) == 12, printf('pass: energy-only finds 12 boundaries in sample 1\n'); else, printf('FAIL: energy-only finds 12 boundaries in sample 1\n'); fails = fails + 1; end
if length(b2) == 14, printf('pass: energy-only finds 14 boundaries in sample 2\n'); else, printf('FAIL: energy-only finds 14 boundaries in sample 2\n'); fails = fails + 1; end

% duration scaling on the two samples
w1 = {'Once,', 'there', 'was', 'a', 'meadow', 'where', 'animals', 'grazed.'};
[s1, info1] = adaptive_word_boundaries('BT_06_F_B_f_v01_s01_r.wav', w1, tab, gmean, gstd);
if size(s1, 1) == 8, printf('pass: sample 1: one span per word\n'); else, printf('FAIL: sample 1: one span per word\n'); fails = fails + 1; end
if all(s1(2:end, 1) >= s1(1:end-1, 2) - 1e-9) && all(s1(:, 2) > s1(:, 1)), printf('pass: sample 1: spans are in order and do not overlap\n'); else, printf('FAIL: sample 1: spans are in order and do not overlap\n'); fails = fails + 1; end
if abs(s1(1, 1) - 1.555) < 1e-6, printf('pass: sample 1: first word starts near 1.555 s\n'); else, printf('FAIL: sample 1: first word starts near 1.555 s\n'); fails = fails + 1; end
if all(info1.known), printf('pass: sample 1: all words are in the table\n'); else, printf('FAIL: sample 1: all words are in the table\n'); fails = fails + 1; end

w2 = {'he''ll', 'go', 'outside', 'and', 'put', 'it', 'on', 'the', 'clothesline'};
[s2, info2] = adaptive_word_boundaries('sraa_mgamaiy_v24_s30.wav', w2, tab, gmean, gstd);
if size(s2, 1) == 9, printf('pass: sample 2: one span per word\n'); else, printf('FAIL: sample 2: one span per word\n'); fails = fails + 1; end
if all(s2(2:end, 1) >= s2(1:end-1, 2) - 1e-9) && all(s2(:, 2) > s2(:, 1)), printf('pass: sample 2: spans are in order and do not overlap\n'); else, printf('FAIL: sample 2: spans are in order and do not overlap\n'); fails = fails + 1; end
if ~info2.known(9) && all(info2.known(1:8)), printf('pass: sample 2: clothesline uses the fallback\n'); else, printf('FAIL: sample 2: clothesline uses the fallback\n'); fails = fails + 1; end
if abs(s2(9, 2) - 3.55) < 1e-6, printf('pass: sample 2: last word ends near 3.55 s\n'); else, printf('FAIL: sample 2: last word ends near 3.55 s\n'); fails = fails + 1; end

% pace-adaptive scaling on the two samples
[p1, pinfo1] = pace_adaptive_word_boundaries('BT_06_F_B_f_v01_s01_r.wav', w1, tab, gmean, gstd);
if size(p1, 1) == 8, printf('pass: pace-adaptive sample 1: one span per word\n'); else, printf('FAIL: pace-adaptive sample 1: one span per word\n'); fails = fails + 1; end
if all(p1(2:end, 1) >= p1(1:end-1, 2) - 1e-9) && all(p1(:, 2) > p1(:, 1)), printf('pass: pace-adaptive sample 1: spans are in order and do not overlap\n'); else, printf('FAIL: pace-adaptive sample 1: spans are in order and do not overlap\n'); fails = fails + 1; end
if abs(p1(1, 1) - 0.870) < 1e-6, printf('pass: pace-adaptive sample 1: first word starts near 0.870 s\n'); else, printf('FAIL: pace-adaptive sample 1: first word starts near 0.870 s (got %.3f)\n', p1(1, 1)); fails = fails + 1; end
if pinfo1.pace >= 0.6 && pinfo1.pace <= 2.0, printf('pass: pace-adaptive sample 1: pace is between 0.6 and 2\n'); else, printf('FAIL: pace-adaptive sample 1: pace is between 0.6 and 2\n'); fails = fails + 1; end

[p2, pinfo2] = pace_adaptive_word_boundaries('sraa_mgamaiy_v24_s30.wav', w2, tab, gmean, gstd);
if size(p2, 1) == 9, printf('pass: pace-adaptive sample 2: one span per word\n'); else, printf('FAIL: pace-adaptive sample 2: one span per word\n'); fails = fails + 1; end
if ~pinfo2.known(9) && all(pinfo2.known(1:8)), printf('pass: pace-adaptive sample 2: clothesline uses the fallback\n'); else, printf('FAIL: pace-adaptive sample 2: clothesline uses the fallback\n'); fails = fails + 1; end
if pinfo2.pace > 1.1, printf('pass: pace-adaptive sample 2: slower pace found (%.2f)\n', pinfo2.pace); else, printf('FAIL: pace-adaptive sample 2: slower pace found\n'); fails = fails + 1; end

% a recording with a long pause: sample 1 has about 3 s of silence before "grazed"
if p1(8, 1) > 8.5 && p1(8, 1) < 9.5, printf('pass: long pause: last word of sample 1 is placed after the pause\n'); else, printf('FAIL: long pause: last word of sample 1 is placed after the pause (got %.3f)\n', p1(8, 1)); fails = fails + 1; end


if fails == 0
  printf('all checks passed\n');
else
  printf('%d checks failed\n', fails);
end

