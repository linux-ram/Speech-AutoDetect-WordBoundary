function [tab, gmean, gstd] = read_word_durations(csvfile)
% Read word_durations.csv into a table with columns word, count, mean, median, mode, std.
% The first line of the file holds the mean and standard deviation over all words,
% which are used for words that are not in the table.
fid = fopen(csvfile, 'r');
header = fgetl(fid);
gmean = sscanf(regexprep(header, '.*global_mean=([0-9.]+).*', '$1'), '%f');
gstd = sscanf(regexprep(header, '.*global_std=([0-9.]+).*', '$1'), '%f');
C = textscan(fid, '%s %f %f %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
fclose(fid);
tab.word = C{1};
tab.count = C{2};
tab.mean = C{3};
tab.std = C{6};
end
