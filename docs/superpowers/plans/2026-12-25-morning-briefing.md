# 아침 브리핑 알림 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 매일 고른 시각 이후 첫 백그라운드 확인에서 "안 읽은 메일 N통, 중요한 것 M통 · 눌러서 들어 보세요" 알림을 한 번 보낸다.

**Architecture:** `workmanager` 주기 작업(약 1시간)이 백그라운드 isolate에서 `AppSettings.load()`와 `MailInbox().load()`로 건수를 세고 `flutter_local_notifications`로 알림. 판단 로직은 순수 함수 `briefingDue`, `briefingText`로 분리해 테스트.

**Tech Stack:** Flutter 3.50.1, workmanager, flutter_local_notifications, flutter_secure_storage.

**Spec:** `docs/superpowers/specs/2026-12-25-morning-briefing-design.md`

## Global Constraints
- 알림 문구는 건수만. 보낸 사람·제목 금지. 메일은 메일 서버와만 통신.
- 기본 꺼짐, 기본 시각 08:00. 하루 한 번(`briefedOn`, `AppSettings.dayKey` 형식). 안 읽은 메일 0통이면 알림 없이 오늘 처리한 것으로 표시.
- 백그라운드에서 Gemma(AI) 호출 금지. 중요 수는 저장된 판정+규칙(`MailInbox`의 기존 계산).
- iOS 키체인: `IOSOptions(accountName: 'Alpha Mail', accessibility: KeychainAccessibility.first_unlock)`. 앱 실행 때 계정을 한 번 다시 저장해 기존 항목도 옮김. macOS 옵션은 그대로.
- 새 오류 문구 규칙(`(X-00)` + help.dart)은 사용자에게 보이는 오류가 생길 때만.
- 커밋하지 않음. 기기 설치는 `adb install -r` / `xcrun simctl install`만. 기존 계정·설정·모델 보존.

## Review Focus
1. 키체인 옵션 변경 뒤 기존 계정이 그대로 불러와짐(옵션이 다른 항목 읽기 실패 → 계정이 사라진 것처럼 보이는 것) → Task 2에서 "읽기 실패 시 이전 옵션으로 읽고 새 옵션으로 다시 저장" 경로와 테스트.
2. 시각 전·이미 보낸 날·꺼짐이면 알림 없음 → Task 1 `briefingDue` 테스트.
3. 백그라운드 작업 실패(네트워크·계정 오류)는 알림 없이 끝나고 `briefedOn`을 바꾸지 않아 다음 주기에 다시 시도 → Task 3.
4. 스위치를 끄면 등록된 작업 취소 → Task 3.
5. 알림 권한 거절 시 스위치가 꺼진 상태로 돌아감 → Task 3.

---

### Task 1: 설정 필드와 순수 함수

**Files:** Modify `lib/screens/settings.dart` (`AppSettings`: `briefing` bool=false, `briefingMinutes` int=480(하루 중 분), `briefedOn` String?; copyWith/toJson/fromJson), Create `lib/mail/briefing.dart`, Test `test/briefing_test.dart`.

**Interfaces (Produces):** `bool briefingDue(AppSettings s, DateTime now)`, `String? briefingText(int unread, int important)`.

- [ ] Step 1 테스트:
```dart
// 꺼짐 → false; 켜짐+07:59 → false; 켜짐+08:00 → true; briefedOn==dayKey(now) → false
expect(briefingText(0, 0), isNull);
expect(briefingText(5, 2), '안 읽은 메일 5통, 중요한 것 2통 · 눌러서 들어 보세요');
expect(briefingText(3, 0), '안 읽은 메일 3통 · 눌러서 들어 보세요');
// JSON 왕복에 세 필드 유지, 옛 settings.json(필드 없음)은 기본값
```
- [ ] Step 2 FAIL 확인 → Step 3 구현 → Step 4 `flutter analyze` + `flutter test` 통과.

### Task 2: 키체인 접근 시점 변경과 이전

**Files:** Modify `lib/mail/mail_account.dart:304-330` (`_storage`, `loadAll`), 앱 시작 경로(`MailInbox.load` 또는 `main.dart`)에서 한 번 다시 저장.
- [ ] `_storage`의 iOptions에 `accessibility: KeychainAccessibility.first_unlock`. `loadAll`은 새 옵션으로 읽고, null이면 옛 옵션(`IOSOptions(accountName: 'Alpha Mail')`)으로 읽어 값이 있으면 새 옵션으로 저장 후 반환(iOS에서만 의미, 다른 플랫폼은 같은 동작).
- [ ] 테스트: `FlutterSecureStorage.setMockInitialValues`로 저장된 계정이 `loadAll`로 읽히는지(기존 테스트 방식 따름).
- [ ] iOS 시뮬레이터에 `simctl install` 뒤 앱 실행, 크래시 없음 확인은 컨트롤러가 함.

### Task 3: 백그라운드 작업·알림·설정 화면

**Files:** `pubspec.yaml`(workmanager, flutter_local_notifications — Flutter 3.50.1과 맞는 최신), `lib/mail/briefing.dart`(`callbackDispatcher` `@pragma('vm:entry-point')`, `Future<void> scheduleBriefing(bool on)`, `Future<bool> askNotificationPermission()`), `lib/main.dart`(Workmanager 초기화, 알림 눌림 → 홈 "읽어 줘" 흐름), `lib/screens/settings.dart` 알림 설정 화면(스위치+시각, iOS 지연 안내 한 줄 "iPhone은 시스템이 확인 시각을 정해서 조금 늦을 수 있어요"), Android `AndroidManifest.xml`(`POST_NOTIFICATIONS`, 패키지 요구 사항), iOS `Info.plist`(`BGTaskSchedulerPermittedIdentifiers`, `UIBackgroundModes` fetch)·`AppDelegate.swift`(workmanager 등록 요구 사항).
- [ ] 작업 본문: `AppSettings.load()` → `briefingDue` 아니면 끝 → `MailInbox().load()` → 안 읽은 합계·중요 수 → `briefingText` null이면 `briefedOn` 저장 후 끝 → 알림 표시 후 `briefedOn` 저장. 예외는 잡아서 끝(저장 안 함).
- [ ] 스위치 켜기: 권한 요청 → 거절이면 꺼진 채로; 허용이면 `scheduleBriefing(true)`(주기 1시간, 안드로이드 네트워크 조건). 끄기: 취소.
- [ ] `flutter analyze` + `flutter test` 통과, `flutter build apk --debug`, `flutter build ios --simulator --debug` 성공.
