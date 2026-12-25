# Speech-AutoDetect-WordBoundary

MATLAB code that finds where words start and end in a recorded sentence, using the short-time energy of the speech. It is a proof of concept, with two sample recordings and their manually labelled word boundaries.

![Manually labelled and automatically detected word boundaries](1.jpg)

## Running it

Run this from the repository folder. `butter` needs the Signal Processing Toolbox.

```matlab
Detect_WordBoundary
```

To use the second recording, change the file name on lines 5 and 11 of the script to `sraa_mgamaiy_v24_s30`, keeping the `.wav` and `.TextGrid` endings.

It also runs in GNU Octave 9.4 with the `signal` package, which is how it was last tested.

## How it works

1. Compute the energy in short overlapping windows.
2. Smooth it with a Butterworth filter.
3. Mark energy above 2.5% of the maximum as speech, and fill in short dips.
4. Each switch between speech and silence is a word boundary.

The TextGrid files are used only to draw the manual boundaries for comparison.

![Speech, short-time energy and smoothed energy](2.jpg)

## Results

It finds 12 boundaries in the first recording and 14 in the second. Many are close to the manual ones, but it misses some and adds some extra. Words often run together without a clear pause, so energy alone can't find every boundary.

[ResultsReport.pdf](ResultsReport.pdf) has the details.

## Word durations

`getAllDuration.py`, written by William Furr, reads the TextGrid files in a folder and saves the duration of every word to `duration.csv`. The included `duration.csv` comes from a larger set of recordings that is not in this repository, and running the script overwrites it.

A next step would be to use these durations to adjust the detected boundaries (adaptive scaling). That is not in the code.

## License

MIT. See [LICENSE](LICENSE).
