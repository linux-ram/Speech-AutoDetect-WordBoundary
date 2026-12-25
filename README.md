# Speech-AutoDetect-WordBoundary

MATLAB code that finds where each word starts and ends in a recorded sentence. It has three detectors:

- Short-time energy marks a boundary where the sound goes quiet or starts again.
- Duration scaling improves on short-time energy by using how long each word usually lasts.
- Pace-adaptive scaling improves on duration scaling by learning how fast the speaker talks.

![Animation of a LibriSpeech recording. Short-time energy marks boundaries inside papers and table, and pace-adaptive scaling places one stretch for each word.](speech-demo.gif)

Duration scaling and pace-adaptive scaling need the words of the script in the order they are spoken. They are meant for someone reading known text.

## Running it

Run these from the repository folder. `butter` needs the Signal Processing Toolbox.

```matlab
% short-time energy
Detect_WordBoundary

% the two scaling methods
Detect_WordBoundary_Adaptive
```

`Detect_WordBoundary_Adaptive` runs on both sample recordings. To use the second one with short-time energy, change the file name on lines 5 and 11 of `Detect_WordBoundary.m` to `sraa_mgamaiy_v24_s30`, keeping the `.wav` and `.TextGrid` endings.

For your own recording, call `adaptive_word_boundaries(wavfile, words, tab, gmean, gstd)` for duration scaling, or `pace_adaptive_word_boundaries(wavfile, words, tab, gmean, gstd)` for pace-adaptive scaling. Give the words in order. `Detect_WordBoundary_Adaptive.m` shows how to load the word durations.

## How they work

Short-time energy computes the energy in short windows, smooths it, and marks energy above 2.5% of the maximum as speech. Each switch between speech and silence is a word boundary.

Duration scaling sets the silence level for each recording from the usual durations of the words in the script. It then places the words in order so they cover the speech, leave out the silence, and stay close to their usual durations.

Pace-adaptive scaling starts from that placement and estimates the speaker's pace: the time the placed words take, not counting pauses, divided by their usual durations. It scales the usual durations by this pace and places the words again. It repeats the estimate and the placement until the pace settles, at most 5 times. It also favours word edges that fall at a dip in the energy.

## Results

Average boundary error in milliseconds on 100 held-out recordings and the two sample recordings. The first sample is "Once, there was a meadow where animals grazed." and the second is "he'll go outside and put it on the clothesline". Lower is better.

| Method | Held-out | First | Second |
|---|--:|--:|--:|
| Short-time energy | 89.8 | 71.4 | 121.1 |
| Duration scaling | 67.3 | 112.1 | 96.3 |
| Pace-adaptive scaling | 62.1 | 47.5 | 59.4 |

The error averages the distance from each reference boundary to the nearest detected one, and the reverse. The held-out reference timings were made by software, not by hand. The two sample recordings have boundaries labelled by hand.

With long pauses added to the held-out recordings, pace-adaptive scaling is worse than duration scaling (71.1 ms against 63.2 ms) and better than short-time energy (91.3 ms).

The two sample recordings helped choose this version, so the held-out recordings are the fairer test.

Short-time energy has a problem. The lips close for sounds like p and b, the energy drops, and it marks a boundary in the middle of a word.

![Reference words, pace-adaptive scaling and short-time energy only on part of a LibriSpeech recording, with yellow bands on the p in papers and the b in table](lip_closures.png)

The yellow bands mark where the lips close for the "p" in "papers" and the "b" in "table". Short-time energy puts a boundary inside both words there, and pace-adaptive scaling does not.

On the 100 held-out recordings, pace-adaptive scaling put a boundary at 40 of the 119 places where the lips close for p, b or m inside a word. Short-time energy did so at 84, and duration scaling at 35, so duration scaling does a little better on this.

A boundary counts here if it is inside the sound, widened by 20 ms on each side, and more than 50 ms from any reference word boundary. Both scaling methods place one stretch per word, so fewer boundaries inside words is partly by design.

## The two sample recordings

The repository includes two sample recordings, "Once, there was a meadow where animals grazed." and "he'll go outside and put it on the clothesline". Both have boundaries labelled by hand, while the held-out recordings use timings made by software.

The first sample, "Once, there was a meadow where animals grazed.", is spoken slowly. On it, duration scaling does worse than short-time energy, 112.1 ms against 71.4 ms. This is why the pace is learned from the recording. Pace-adaptive scaling cuts the error to 47.5 ms.

https://github.com/user-attachments/assets/44a4bce8-0a82-4191-9d53-e36a4e2b0314

The second sample, "he'll go outside and put it on the clothesline", has a word that is not in `word_durations.csv`, "clothesline". Pace-adaptive scaling cuts the error to 59.4 ms, from 121.1 ms for short-time energy and 96.3 ms for duration scaling.

https://github.com/user-attachments/assets/c34fe505-3b14-4858-bcce-237361884a8c

![Manual labels, duration scaling, pace-adaptive scaling and short-time energy on the two sample recordings, with yellow bands on closures inside words](adaptive_comparison.png)

The yellow bands mark closures inside a word, where the sound drops and short-time energy marks a boundary. In the first sample, the band is on the "g" at the start of "grazed". In the second sample, the bands are on the "p" in "put", the "t" at the end of "it", the "k" at the start of "clothesline", and a short closure inside "clothesline". Pace-adaptive scaling keeps each of these words in one piece.

## Why it generalizes

Pace-adaptive scaling is not trained on any speaker. The table of usual word durations is fixed, and only the pace is estimated, from the recording itself.

The 100 held-out recordings come from 31 speakers. None of these recordings or speakers were used to set the parameters. On them, pace-adaptive scaling had a lower error than duration scaling on 68 of the 100, and a lower error than short-time energy on 83 of the 100. On 17 slow held-out recordings from 11 speakers, the average error was 86.4 ms, against 99.0 ms for duration scaling and 102.9 ms for short-time energy.

[ResultsReport.pdf](ResultsReport.pdf) covers the original work, including the first idea for scaling word durations.

## Word durations

`word_durations.csv` has the count, mean, median, mode and standard deviation for 18,176 words. `make_word_durations.py` builds it from the LibriSpeech training recordings. A word that is not in the table uses the average for all words. In the second sample recording, "clothesline" is one of these.

`duration.csv` is from the original work. `getAllDuration.py`, written by William Furr, reads the TextGrid files in a folder and saves the duration of every word to `duration.csv`. The included `duration.csv` comes from a larger set of recordings that is not in this repository, and running the script overwrites it.

## Credits

[LibriSpeech](https://www.openslr.org/12) is by Vassil Panayotov and others. The word timings are from [LibriSpeech Alignments](https://zenodo.org/records/2619474) by Loren Lugosch, made with the Montreal Forced Aligner. Both are under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). `word_durations.csv` is derived from them, and `speech-demo.gif` and `lip_closures.png` use LibriSpeech recording 1580-141083-0025.

## License

MIT. See [LICENSE](LICENSE).
