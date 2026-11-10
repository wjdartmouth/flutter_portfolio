# Architecture

Shared shape for every app in this repo:

```
App entry → Riverpod providers → Repositories / services → Local DB or network
                 ↓
           Widgets (Flutter)
```

| Concern | Approach |
|---------|----------|
| Navigation | `go_router`, including deep links where the app has a natural target (Recall decks) |
| State | Riverpod; presentation, domain, and data stay in separate feature folders |
| Models | `freezed` and `json_serializable` |
| Theming | Material 3, light and dark, with a shared typography and spacing language |
| Persistence | Drift in FieldNotes; lighter local storage only where an app needs it |
| Networking | Dio in EdPath, with cache, timeout, retry, and typed failures |
| Device APIs | Isolated behind small service interfaces in SessionBoard so tests can fake them |
| Tests | Unit and widget tests on domain and important UI; golden tests on FocusTrack |

## Folder shape inside an app

Once generated, each app should look roughly like this:

```
lib/
  app/           # bootstrap, router, theme
  features/
    <feature>/
      presentation/
      domain/
      data/
  shared/        # widgets, theme extensions, utilities used by more than one feature
test/
```

No business logic in widgets. Repositories are the only place that talks to Drift, Dio, or a plugin.

## Why one stack

Reviewers should see one approach used well, not five different state-management experiments. The variation is in what each app proves — UI, state, local data, networking, device APIs — not in a new architecture every time.
