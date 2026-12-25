% Duration scaling and pace-adaptive scaling on the two sample recordings.
% Both need the words in the order they are spoken, so they are meant for a speaker
% reading a known script.
clear all; close all; clc
if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end

[tab, gmean, gstd] = read_word_durations('word_durations.csv');

files = {'BT_06_F_B_f_v01_s01_r', 'sraa_mgamaiy_v24_s30'};
for f = 1:length(files)
  name = files{f};
  [x, fs] = audioread([name '.wav']);
  if size(x, 2) > 1, x = mean(x, 2); end
  t = (1:length(x)) / fs;

  % words and manual boundaries from the TextGrid, used for the word list and the comparison
  txt = fileread([name '.TextGrid']);
  tok = regexp(txt, 'xmin = ([\d.]+)\s+xmax = ([\d.]+)\s+text = "([^"]*)"', 'tokens');
  words = {}; manual = [];
  for i = 1:length(tok)
    if ~isempty(tok{i}{3})
      words{end+1} = tok{i}{3};
      manual = [manual; str2double(tok{i}{1}), str2double(tok{i}{2})];
    end
  end

  [spans, info] = adaptive_word_boundaries([name '.wav'], words, tab, gmean, gstd);
  [pspans, pinfo] = pace_adaptive_word_boundaries([name '.wav'], words, tab, gmean, gstd);
  [energy_bounds] = energy_word_boundaries([name '.wav']);

  printf('%s\n', name);
  printf('  silence threshold %.1f dB below the peak\n', info.threshold_db);
  for i = 1:length(words)
    tag = ''; if ~info.known(i), tag = '  (not in duration table)'; end
    printf('  %-12s manual %5.2f %5.2f   duration %5.2f %5.2f   pace-adaptive %5.2f %5.2f%s\n', words{i}, manual(i, 1), manual(i, 2), spans(i, 1), spans(i, 2), pspans(i, 1), pspans(i, 2), tag);
  end
  printf('  pace estimate %.2f\n', pinfo.pace);
  printf('  energy-only boundaries:'); printf(' %.2f', energy_bounds); printf('\n');

  figure
  rows = {manual, 'Manually labelled word boundaries'; spans, 'Duration scaling'; pspans, 'Pace-adaptive scaling'; [], 'Short-time energy only'};
  for r = 1:4
    subplot(4, 1, r), plot(t, x, 'b'), hold on
    axis([0 length(x)/fs 1.05*min(x) 1.05*max(x)])
    if r < 4
      for i = 1:size(rows{r, 1}, 1)
        plot([rows{r, 1}(i, 1) rows{r, 1}(i, 1)], ylim, 'r')
        plot([rows{r, 1}(i, 2) rows{r, 1}(i, 2)], ylim, 'r')
        if r == 3, text(mean(pspans(i, :)), 0.8*max(x), words{i}, 'HorizontalAlignment', 'center'); end
      end
    else
      for i = 1:length(energy_bounds), plot([energy_bounds(i) energy_bounds(i)], ylim, 'r'), end
    end
    title(rows{r, 2})
    hold off
  end
  print('-dpng', '-r100', sprintf('adaptive_%s.png', name));
end
