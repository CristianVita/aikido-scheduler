# Antrenamente Aikido — Aikido Training Tracker

*English · [Română](README.ro.md)*

An Android app that tracks attendance at Aikido training, instead of a manually filled-in spreadsheet. On every training evening, the phone asks whether you went, and the answer is saved in a calendar with statistics.

The idea behind it, whatever the sport: **remind you proactively and keep a calendar log**, so staying organized takes less effort. Aikido on Monday, Wednesday and Friday is the current setup.

Built with the help of AI (Claude), from the author's requirements.

## Two versions

| | Android (stable) | New version (testing) |
|---|---|---|
| Phones | Android | Android and iPhone |
| Code | this branch, Kotlin | [`flutter` branch](https://github.com/CristianVita/aikido-scheduler/tree/flutter/flutter), Flutter |
| Download | the release marked **Latest** | iPhone only: [test release](https://github.com/CristianVita/aikido-scheduler/releases/tag/ios-test-3); no Android download yet |

This page describes the stable Android app. The new version also lets you:

- **choose your own training days and hours**, starting from a date you pick, without rewriting the past;
- answer "Are you still going?" inside the app too, not only from the notification.

**iPhone:** install it for free with SideStore, following the [step by step guide](https://github.com/CristianVita/aikido-scheduler/blob/flutter/flutter/IOS.ro.md) (in Romanian). It hasn't been tried on a real iPhone yet, and there is no automatic backup there.

## What it does

- **It asks you, so you don't have to remember.** After training time, you get a notification with two buttons, **Attended** and **Did not attend**, which you answer directly, without opening the app.
- **It doesn't forget anything.** If a day is left unanswered, the app keeps track and asks again the next day, until you answer.
- **It accounts for stages and exams**, which can fall on any day, not just the usual training days.
- **It stays quiet while you're on vacation.** Mark a date range once, and you won't be asked about any of those days — not even later. Questions pick back up on the next training day after it.
- **It shows a colour-coded calendar**: green for attended, red for missed, grey for "not held", gold for exams, and blue for vacation.
- **It checks your calendar**, if you want: when another event clashes with training, it asks an hour before whether you're still going.
- **It calculates statistics** per month and per year: how many trainings you attended out of how many were scheduled, past and upcoming.
- **It backs itself up**, once a week, to a file you choose, for example on Google Drive.

## How it works, step by step

### Training schedule

The app assumes training on **Monday, Wednesday and Friday**. These days are fixed in the code and can't be changed from the app; if your dojo has a different schedule, the code needs to be changed.

### The daily question

Every training day, at a time you choose in Settings (21:00 by default), the app checks whether any days are still unanswered:

- **Today** only counts after the chosen time, so you aren't asked before the training has actually happened.
- **Past days**, if left unanswered, show up right away, oldest first.
- Each open day gets its **own notification**, with **Attended** / **Did not attend** buttons. Answering one immediately brings up the next one, if there's still an unresolved day.
- You can also answer later, from the app itself: days still open show up on the home screen.

Android can delay the notification by up to an hour, because of the phone's battery optimizations.

### Stages and exams

From the home screen or the calendar, you can add a stage or an exam on a single day or a range of days, with a name you choose (for example "Perpelici seminar"). These days get asked about the same way as regular training, even though they aren't a usual training day.

### Calendar events

Optionally, from Settings, you can turn on the **calendar check**. At 19:00 on training days, the app looks at the phone's calendar (Google Calendar included) for events between 20:00 and 21:00. If it finds one, it asks "You have «Meeting» at 19:30. Are you still going to training today?":

- **Not going** — the day is marked as missed right away and you won't be asked about it again.
- **Going** — nothing changes; after training you get the usual question.

All-day, cancelled and declined events are ignored. The calendar is only read, on the phone; nothing is stored or sent. Android can delay the check, and if it arrives after 20:00 it doesn't ask anything.

### Possible answers

- **Attended** — counted as present in the statistics.
- **Did not attend** — counted as absent in the statistics.
- **Not held** — for days when training was cancelled or didn't concern you (for example, someone else's exam). Not counted in the statistics.

Any answer can be changed at any time, from the calendar.

### Vacation

From the home screen or the calendar, choose **Vacation** instead of a stage or exam, and pick a date range. Every day in that range is marked right away, with no name needed:

- **No question, ever, for those days** — not while you're away, and not retroactively once you're back. They're excluded the same way "not held" days are.
- **Training resumes asking on its own** at the next training day after the range ends.
- **Not counted in statistics**, same as "not held".
- **Removing it** from a day (in the calendar) clears the whole contiguous vacation block at once, not just that one day.

### Calendar and statistics

The calendar shows each day coloured by its answer. The home screen and the calendar show statistics as "x / total":

- **The total** covers every training day (Monday, Wednesday, Friday) in the period, plus stages and exams, **including days that haven't happened yet**. Days marked "not held" are left out of the total.
- **The percentage** is calculated only from days already answered, so it stays meaningful mid-month, instead of dropping artificially because of upcoming days.

### Backups

Data stays only on the phone, in a local database; the app has no server and doesn't send anything anywhere on its own.

- **Manual backup**, from Settings: save a file whenever you want, for example before switching phones.
- **Automatic backup**, also from Settings: choose a file once, usually on Google Drive, and the app overwrites it once a week, as long as the phone has internet.
- **Restore**: replaces all data in the app with what's in the chosen file. A file that isn't a valid backup is rejected, without changing anything.

A backup doesn't save the question time, only the attendance data.

## Installation

The app isn't on Google Play. It's installed from the APK file, downloaded from this repo's **Releases** section:

1. Download the `.apk` file from the release marked **Latest**.
2. Open it on your phone. If a warning about "unknown sources" appears, allow the install.
3. On first launch, allow notifications, otherwise the daily question can't appear.
4. Recommended: exclude the app from the phone's battery optimization, so notifications and the automatic backup aren't blocked.

Requires Android 8.0 or newer.

### Automatic updates with Obtainium

Without Google Play, new versions don't arrive on their own. To get them automatically, you can use [Obtainium](https://github.com/ImranR98/Obtainium), a free app that tracks releases published on GitHub:

1. Install Obtainium, from the **Releases** section of its GitHub page or from F-Droid.
2. In Obtainium, tap **Add App** and enter this repo's link: `https://github.com/CristianVita/aikido-scheduler`.
3. If the app is already installed, Obtainium recognizes it and just tracks it; otherwise, it installs it.

From then on, when a new version comes out, you get a notification and install it with a single tap. Your data stays untouched.

## Starting fresh

The app starts with no attendance history: the file loaded on first install (`app/src/main/assets/history.json`) is an empty template, with today's date as the tracking start. Anyone installing it begins with their own blank slate, not anyone else's data, and won't be asked about days before they installed it.

## Technologies used

Kotlin and Jetpack Compose (Material 3), a local SQLite database, native Android notifications, and backups through the Android file picker (no Google Cloud account or own server).
