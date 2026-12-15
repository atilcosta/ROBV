# ROBV
Indicator Relative On Balance Volume

## MQL5 indicator

`ROBV.mq5` shows the relative strength of buyer and seller volume in a separate chart window:

- Accumulates volume over a configurable number of bars or resets at the start of each trading session.
- Classifies each bar by comparing close against the previous close or the open price.
- Uses tick volume or real volume as the selected volume source.
- Displays buyer and seller strength as percentages from 0-100% or as a centered histogram from -100 to +100.
- Provides optional alerts when a dominant side exceeds the configured threshold or volume strength crosses 50%.

Copy `ROBV.mq5` to the MetaTrader 5 `MQL5/Indicators` folder, then attach it to a chart.
