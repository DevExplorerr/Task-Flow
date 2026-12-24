# Task Flow

Task Flow is a Flutter task manager backed by Firebase Authentication and Cloud Firestore. It supports per-user task lists, offline persistence, local reminders, and light and dark themes.

## Screenshots

| Home (Light) | Home (Dark) | Add Task | Drawer |
|---------------|--------------|-----------|---------|
| ![Home Light](assets/home_light.png) | ![Home Dark](assets/home_dark.png) | ![Add Task](assets/add_task.png) | ![Drawer](assets/drawer.png) |

## Features

- Create, edit, complete, search, and delete tasks; delete all tasks at once.
- Sign up and sign in with email and password, reset a password, update a username, and change a password.
- Store each user's tasks in Firestore and receive real-time updates.
- Cache tasks locally and queue Firestore writes while offline.
- Set one-time local reminders for tasks. Completed, deleted, expired, or removed-task reminders are not kept pending.
- Disable reminders from Settings; enabling them again resynchronizes future, incomplete tasks.
- Choose light, dark, or system theme.

## Technology

- Flutter and Dart
- Provider for app state
- Firebase Authentication and Cloud Firestore
- `flutter_local_notifications` and `permission_handler`
- Shared Preferences for local settings
- `timezone`, `intl`, and Google Fonts

## Requirements

- Flutter SDK with Dart `^3.6.1`
- A Firebase project with Email/Password Authentication and Cloud Firestore enabled
- Android Studio or another Flutter-supported development environment

## Android reminders

- The app requests notification and exact-alarm access when a reminder is set, not while restoring reminders in the background.
- If exact-alarm access is unavailable, the reminder is scheduled with Android's inexact allow-while-idle mode.
- Reminders are one-time notifications; they do not repeat yearly.
- On Tecno, Infinix, and itel phones, allow Task Flow to run under **App management > App launch** to improve background reminder delivery.
- Users can disable notifications in the app's General settings. Re-enabling notifications reschedules future reminders for incomplete tasks.

## Project layout

```text
lib/
  logic/
    provider/   # Task, theme, and settings state
    services/   # Firebase authentication and local notifications
  presentation/ # Screens and reusable widgets
test/           # Automated tests
android/        # Android app and notification configuration
```

## UI Highlights

- Animated bottom sheets with Cupertino transitions  
- Minimalist drawer navigation  
- Snackbars for all user feedback  
- Custom text fields, buttons, and date/time pickers  
- Smooth light/dark theme switching  

## Core Functionalities

| Module | Description |
|--------|-------------|
| **Auth Service** | Handles Firebase login/logout/register |
| **Task Provider** | Manages Firestore task operations |
| **Theme Provider** | Toggles between light/dark/system modes |
| **Notification Service** | Schedules, cancels, and handles reminders |

## Developer

**Muhammad Saad Jamal**  
Mobile App Developer (Flutter) 
🌐 [Linkedin](https://www.linkedin.com/in/muhammadsaadjamal/)  
✉️ hello@saadjamal.deb 

## Future Enhancements

- Task sharing & collaboration  
- Calendar view integration  
- Smart task prioritization using AI  
- Cross-platform desktop & web support  
