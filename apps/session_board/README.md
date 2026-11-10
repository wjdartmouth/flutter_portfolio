# SessionBoard

A counseling session scheduler.

| | |
|--|--|
| **Pillar** | Notifications, calendar, and device features |
| **Window** | 19 January – 1 February 2027 |
| **Package** | `session_board` |
| **Status** | Not started (folder reserved 10 November 2026) |
| **Adds** | Local notifications, time zones, and calendar export or device calendar |
| **Screens** | About five: calendar, session detail, create or edit, reminder settings, empty state |

## In scope

- A calendar of counseling sessions, with create and edit flows
- Reminder notifications and time-zone-aware scheduling
- ICS export or a write to the device calendar

## Out of scope

- A real booking marketplace, video calls, and payments

## Run

```bash
cd apps/session_board
flutter pub get
flutter run
```

This folder will hold a standard Flutter project once Phase work for this app begins.
