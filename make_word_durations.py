"""Build word_durations.csv from the LibriSpeech alignments of the training splits.

Source: LibriSpeech Alignments by Loren Lugosch, https://zenodo.org/records/2619474
(CC BY 4.0), made with the Montreal Forced Aligner from LibriSpeech
(https://www.openslr.org/12, CC BY 4.0). Only train-clean-100, train-clean-360
and train-other-500 are used.

Usage: python3 make_word_durations.py ALIGN_DIR OUT.csv
ALIGN_DIR holds the extracted train-clean-100, train-clean-360 and train-other-500 folders.
"""
import sys, os, glob, re, csv, collections
import numpy as np
from scipy.stats import gaussian_kde

MIN_COUNT = 20

def read_words(path):
    txt = open(path, encoding='utf-8', errors='replace').read().replace('\r', '')
    m = re.search(r'name = "words"(.*?)(?:\n\s*item \[\d+\]:|\Z)', txt, re.S)
    if not m:
        return []
    return re.findall(r'xmin = ([\d.eE+-]+)\s*\n\s*xmax = ([\d.eE+-]+)\s*\n\s*text = "(.*?)"', m.group(1))

def kde_mode(v):
    # peak of a Gaussian kernel density estimate (Scott's bandwidth), searched on a fine grid
    v = np.asarray(v)
    if len(v) < 3 or np.std(v) == 0:
        return float(np.median(v))
    kde = gaussian_kde(v)
    grid = np.linspace(max(0, v.min() - 0.05), v.max() + 0.05, 2000)
    return float(grid[np.argmax(kde(grid))])

def main(align_dir, out):
    d = collections.defaultdict(list)
    files = 0
    for split in ('train-clean-100', 'train-clean-360', 'train-other-500'):
        for f in sorted(glob.glob(os.path.join(align_dir, split, '*', '*', '*.TextGrid'))):
            files += 1
            for a, b, t in read_words(f):
                t = t.strip().lower()
                if t and t != '<unk>':
                    d[t].append(float(b) - float(a))
    allv = np.concatenate([np.asarray(v) for v in d.values()])
    rows = []
    for w in sorted(d):
        v = np.asarray(d[w])
        if len(v) >= MIN_COUNT:
            rows.append([w, len(v), np.mean(v), np.median(v), kde_mode(v), np.std(v, ddof=1)])
    with open(out, 'w', newline='') as fh:
        fh.write('# global_mean=%.4f global_std=%.4f words_total=%d instances=%d files=%d\n' %
                 (allv.mean(), allv.std(), len(d), len(allv), files))
        wr = csv.writer(fh, lineterminator='\n')
        wr.writerow(['word', 'count', 'mean', 'median', 'mode', 'std'])
        for r in rows:
            wr.writerow([r[0], r[1]] + ['%.4f' % x for x in r[2:]])
    print('files', files, 'words', len(d), 'instances', len(allv), 'rows written', len(rows))

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
