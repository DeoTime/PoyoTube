# Notices

`Modules/Sideload.x` makes a re-signed app report its original bundle ID, so that Google lets you sign in.

- Which `NSBundle` and SSO methods to hook comes from [IAmYouTube](https://github.com/PoomSmart/IAmYouTube), under the license below.
- That notifications need the installed ID instead was found by [uYouEnhanced](https://github.com/arichornlover/uYouEnhanced). None of its code is used.

## Playback recovery

References for the YouTube player methods in `Modules/PlayerNativeRetry.m` include [YouTubeHeader](https://github.com/PoomSmart/YouTubeHeader), [YTPlaybackFix](https://github.com/Mark02-2012/YTPlaybackFix/blob/main/Refresh.xm) by Mark02 for the retry responder, and [YTKACE](https://github.com/itzzace/ytkace/blob/main/Tweak/Features/Playback/PlaybackFixHooks.mm) for the media player callback. PoyoTube selects an action at runtime and manages its own retry and resume logic.

## IAmYouTube

```
MIT License

Copyright (c) 2021 - 2026 PoomSmart

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
