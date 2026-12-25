# Speech-AutoDetect-WordBoundary

MATLAB code that finds word start and end times in a recorded sentence. It includes three detectors:

- **Short-time energy** marks a boundary when the sound drops to silence or starts again.
- **Duration scaling** improves on short-time energy using each word's usual duration.
- **Pace-adaptive scaling** improves on duration scaling by estimating how fast the speaker talks.

https://github.com/user-attachments/assets/bcf8f6d2-961b-499e-8742-4cb91730c825

Clip 1: LibriSpeech recording ("the papers sheet by sheet from the central table"). Yellow bands mark lip closures on the "p" in "papers" and the "b" in "table". Short-time energy marks a boundary inside both words; pace-adaptive scaling keeps both intact.

Duration scaling and pace-adaptive scaling require the script's words in spoken order (so their panels in the clips show word labels); short-time energy does not use the transcript.

## Running it

Run these from the repository folder (`butter` needs the Signal Processing Toolbox):

```matlab
% short-time energy
Detect_WordBoundary

% duration scaling and pace-adaptive scaling
Detect_WordBoundary_Adaptive
```

`Detect_WordBoundary_Adaptive` runs on both sample recordings. To run `Detect_WordBoundary` on the second sample, change lines 5 and 11 to `sraa_mgamaiy_v24_s30`.

For your own recording, call `adaptive_word_boundaries(wavfile, words, tab, gmean, gstd)` or `pace_adaptive_word_boundaries(wavfile, words, tab, gmean, gstd)` with the words in order. See `Detect_WordBoundary_Adaptive.m` for loading `word_durations.csv`.

## How they work

- **Short-time energy** computes smoothed short-window energy and marks anything above 2.5% of the peak as speech. Each speech/silence switch is a word boundary.
- **Duration scaling** picks a silence threshold from the script's usual word durations, then places the words in order across the speech segments so they stay close to their usual lengths.
- **Pace-adaptive scaling** estimates the speaker's pace from that initial placement (placed speech time divided by usual durations), rescales the durations, and re-places the words. It repeats until the pace settles (at most 5 times), favouring word edges at energy dips.

## Results

Average boundary error in milliseconds (lower is better) on 100 held-out LibriSpeech recordings (31 speakers, software-aligned) and the two bundled sample recordings (hand-labelled):

| Method | Held-out | First | Second |
|---|--:|--:|--:|
| Short-time energy | 89.8 | 71.4 | 121.1 |
| Duration scaling | 67.3 | 112.1 | 96.3 |
| Pace-adaptive scaling | 62.1 | 47.5 | 59.4 |

Error averages the distance from each reference boundary to the nearest detected boundary and back. The two samples helped pick this version, so the held-out set is the fairer test. With long pauses added to the held-out set, pace-adaptive scaling is worse than duration scaling (71.1 ms vs 63.2 ms) and better than short-time energy (91.3 ms).

Across the 100 held-out recordings, short-time energy placed a boundary at 84 of 119 mid-word lip closures (p, b, m), pace-adaptive scaling at 40, and duration scaling at 35 (counted within the closure widened by 20 ms and >50 ms from any reference word edge; placing one stretch per word helps both scaling methods by design).

## The two sample recordings

https://github.com/user-attachments/assets/5657b4d6-49b2-4d2e-99ae-247a1adae682

Clip 2: First sample ("Once, there was a meadow where animals grazed."). Spoken slowly, so fixed duration scaling does worse than short-time energy (112.1 ms vs 71.4 ms); pace-adaptive scaling cuts the error to 47.5 ms. The yellow band marks the "g" at the start of "grazed", where short-time energy splits the word.

https://github.com/user-attachments/assets/0d932bd0-02e4-4774-88ba-8d0c75abf858

Clip 3: Second sample ("he'll go outside and put it on the clothesline"). Includes "clothesline", which is not in `word_durations.csv`. Pace-adaptive scaling cuts the error to 59.4 ms (from 121.1 ms for short-time energy and 96.3 ms for duration scaling). Yellow bands mark closures on the "p" in "put", "t" in "it", "k" at the start of "clothesline", and a short closure inside "clothesline"; pace-adaptive scaling keeps each word in one piece.

## Why it generalizes

Pace-adaptive scaling is not trained on any speaker; only the pace is estimated from the recording itself. Across the 100 held-out recordings (31 unseen speakers), it beat duration scaling on 68 and short-time energy on 83. On 17 slow held-out recordings (11 speakers), average error was 86.4 ms, versus 99.0 ms for duration scaling and 102.9 ms for short-time energy.

[ResultsReport.pdf](ResultsReport.pdf) covers the original work.

## Word durations

`word_durations.csv` holds count, mean, median, mode, and standard deviation for 18,176 words, built by `make_word_durations.py` from LibriSpeech training data. Unknown words (such as "clothesline") fall back to the overall average.

`duration.csv` is from the original work. `getAllDuration.py` (by William Furr) reads TextGrid files in a folder and overwrites `duration.csv`.

## Credits

[LibriSpeech](https://www.openslr.org/12) (Vassil Panayotov et al.) and [LibriSpeech Alignments](https://zenodo.org/records/2619474) (Loren Lugosch, Montreal Forced Aligner), both [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). `word_durations.csv` and Clip 1 (1580-141083-0025) come from them.

## License

MIT. See [LICENSE](LICENSE).
