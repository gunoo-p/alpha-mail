# 첫 사용 이탈 줄이기 (보완점 1~4) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 예시 메일 답장 체험, 네이버 실패 안내, 모델 받기 전 저장 공간 확인, 블루투스 권한 전 안내를 기존 화면에 더한다.

**Architecture:** 네 개의 독립된 작은 수정. 저장 공간만 새 네이티브 메서드 채널(`alphamail/storage`)이 필요하고, 나머지는 Dart만 바꾼다.

**Tech Stack:** Flutter/Dart, Kotlin(`MainActivity.kt`), Swift(`AppDelegate.swift`), flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-25-first-use-dropoff-design.md`

## Global Constraints
- 새 패키지 추가 없음. 메일 내용·음성을 외부로 보내지 않음.
- 새 오류 문구는 한 줄 + 끝에 `(X-00)` 코드, 설명은 `lib/screens/help.dart`의 `problems`에.
- 공통 부품은 `lib/widgets.dart` 것을 씀. 사용자 문구는 한국어 존댓말 "~해요".
- 커밋하지 않음(사용자가 따로 지시). 각 Task 끝의 확인은 `flutter analyze`(새 issue 없음) + `flutter test`(전부 통과).
- 기기 설치는 `adb install -r` / `xcrun simctl install`만.

## Review Focus
1. 예시 메일에서 "보내기"·음성 "보내"가 실제 SMTP를 부르지 않음 → Task 1 위젯 테스트.
2. 받는 사람 주소가 빈 예시 메일 답장에서 낭독·화면이 "에게"만 남거나 예외 나지 않음 → Task 1 테스트(`recipientForSpeech('')`, 화면 렌더).
3. 저장 공간을 알 수 없을 때(`null`) 받기가 막히지 않음 → Task 3 `spaceProblem(null, …)` 테스트.
4. 이미 일부 받은 모델은 남은 파일 크기만으로 공간을 셈 → Task 3 (`start`의 `missing` 기준).
5. 블루투스 권한이 이미 있으면 안내 대화상자가 다시 뜨지 않음 → Task 4 (`Bluetooth.allowed()` 분기).

---

### Task 1: 예시 메일도 답장 가능

**Files:**
- Modify: `lib/screens/mail_view.dart:62-66` (`canReply`)
- Modify: `lib/screens/voice_home.dart` (~600, `canReply` 사용처 — 문구가 "예시 메일은 답장할 수 없어요" 류면 제거/수정)
- Modify(필요 시): `lib/mail/profile.dart` `recipientForSpeech`, `lib/screens/compose.dart` 받는 사람 표시
- Test: `test/mail_view_test.dart`

**Interfaces:** Produces `bool canReply(Mail mail)` — 보낸 메일(`folder == MailFolder.sent`)만 false.

- [ ] **Step 1: 실패하는 테스트**
```dart
test('예시 메일도 답장할 수 있고 보낸 메일은 아님', () {
  expect(canReply(mockMails[0]), isTrue);
  // 보낸 메일: 기존 테스트의 sent 메일 생성 방식을 따름
  expect(canReply(sentMail), isFalse);
});
testWidgets('예시 메일 답장의 보내기는 실제로 보내지 않음', (t) async {
  // BriefingScreen(mails: mockMails) → '답장하기' 탭 → 본문 입력 → '보내기' 탭
  // expect(find.text('예시 메일이라 실제로 보내지 않았어요'), findsOneWidget);
});
```
- [ ] **Step 2:** `flutter test test/mail_view_test.dart` → 첫 테스트 FAIL.
- [ ] **Step 3:** `canReply`를 `mail.folder != MailFolder.sent`로. 받는 사람 주소가 빈 경우 작성 화면은 보낸 사람 이름(`mail.from`)을 보여 주고, `recipientForSpeech`/낭독은 이름을 씀(`'김서연 매니저에게 보낼 답장 내용을 말씀해 주세요'`). 계정 없는 발송 처리(`compose.dart` `_send`의 `sender == null`)는 그대로.
- [ ] **Step 4:** `flutter analyze` + `flutter test` 통과.

### Task 2: 네이버 연결 단계 체크와 실패 문구

**Files:**
- Modify: `lib/screens/connect.dart` (3단계 안내 위젯 ~240-270)
- Modify: `lib/mail/mail_account.dart:714` (`mailError` 네이버 분기)
- Modify: `lib/screens/help.dart` `problems['L-01']`
- Test: `test/korean_mail_test.dart` 또는 `mailError`를 이미 다루는 테스트 파일

**Interfaces:** `mailError(MailService.naver, ImapException(...))` 문구 변경만.

- [ ] **Step 1: 실패하는 테스트**
```dart
test('네이버 로그인 실패는 두 원인을 알려 줌', () {
  final m = mailError(MailService.naver, ImapException(null, 'NO auth'));
  expect(m, contains('IMAP'));
  expect(m, contains('애플리케이션 비밀번호'));
  expect(m, endsWith('(L-01)'));
});
```
- [ ] **Step 2:** 해당 테스트 FAIL 확인.
- [ ] **Step 3:** 문구: `'IMAP 사용을 켰는지, 평소 비밀번호가 아닌 애플리케이션 비밀번호를 넣었는지 확인해 주세요. (L-01)'`. 네이버 서버 응답으로 원인을 구분하지 않음(실제 응답 문구를 확인할 수단이 없음 — 내 판단). `help.dart` L-01 설명을 이 두 원인과 확인 순서로 맞춤. `connect.dart` 각 단계 카드에 "했어요" 체크(`Checkbox` 또는 기존 칩, 화면 상태만, 저장 안 함).
- [ ] **Step 4:** `flutter analyze` + `flutter test` 통과.

### Task 3: 모델 받기 전 저장 공간 확인

**Files:**
- Create: `lib/storage.dart`
- Modify: `android/app/src/main/kotlin/com/applegend/alphamail/MainActivity.kt` (새 채널 `alphamail/storage`, 메서드 `freeBytes` → `StatFs(filesDir.path).availableBytes`)
- Modify: `ios/Runner/AppDelegate.swift` (같은 채널, `volumeAvailableCapacityForImportantUsageKey`로 Application Support 볼륨)
- Modify: `lib/voice/model_downloads.dart` `start`, `lib/mail/summary.dart` `download`, 그 호출부(`grep -n "\.start(\|\.download()" lib`)
- Modify: `lib/screens/help.dart` (`'M-01'` 저장 공간 부족)
- Test: `test/storage_test.dart`

**Interfaces:**
- Produces: `Future<int?> freeBytes()` (채널 실패·미구현이면 null), `String? spaceProblem(int? free, int need)`, `class NoSpace implements Exception { final String message; }`.
- `ModelDownloads.start`와 `Summarizer.download`는 시작 전에 `spaceProblem`이 null이 아니면 `NoSpace(message)`를 던지고 아무것도 받지 않음. 호출부는 `NoSpace`를 잡아 `showProblem(context, e.message)`.

- [ ] **Step 1: 실패하는 테스트**
```dart
test('공간을 모르면 막지 않음', () => expect(spaceProblem(null, 1 << 30), isNull));
test('충분하면 null', () => expect(spaceProblem(4 << 30, 2 << 30), isNull));
test('모자라면 더 필요한 GB를 알려 줌', () {
  // need 2.6GB + 여유 500MB, free 1GB → 약 2.1GB 부족
  expect(spaceProblem(1000000000, 2588147712),
      '저장 공간이 2.1GB 더 필요해요. (M-01)');
});
```
- [ ] **Step 2:** FAIL 확인(`spaceProblem` 없음).
- [ ] **Step 3:** `spaceProblem`: 여유분 500,000,000바이트, 부족분 = need + 여유 − free, 10^9 기준 GB 소수 첫째 자리 올림. `start`의 need = `missing` 파일들의 `model.files[metaData]` 합. `download`의 need = `Summarizer.bytes` − 이미 받은 부분(모르면 전체).
- [ ] **Step 4:** `flutter analyze` + `flutter test` 통과. 안드로이드 에뮬레이터에 `adb install -r` 후 앱이 켜지고 AI 모델 화면이 열리는지 확인(공간이 충분해 막히지 않아야 함).

### Task 4: 블루투스 권한 전 안내

**Files:**
- Modify: `lib/bluetooth.dart` (`static Future<bool> allowed()` 추가)
- Modify: `MainActivity.kt` (`"allowed"` → `canConnect()`), `AppDelegate.swift`(iOS는 `CBManager.authorization == .allowedAlways`; 기존 Bluetooth.swift 방식 따름)
- Modify: `lib/screens/settings.dart` `_pickDevice` (~291)
- Test: `test/widget_test.dart` 또는 설정 화면 테스트가 있는 파일

**Interfaces:** Produces `Bluetooth.allowed()`.

- [ ] **Step 1:** 테스트: 채널을 목으로 `allowed=false`일 때 자동 실행을 누르면 안내 문구 `'차나 이어폰에 연결되면 안 읽은 메일을 자동으로 읽어 드려요. 이를 위해 블루투스 권한이 필요해요.'`가 보이고, [취소]면 `devices`가 불리지 않음. `allowed=true`면 안내 없이 바로 기기 목록.
- [ ] **Step 2:** FAIL 확인.
- [ ] **Step 3:** `_pickDevice` 시작에서 `!await Bluetooth.allowed()`면 `showDialog`(버튼 [취소]/[계속]); 계속일 때만 `Bluetooth.devices()`.
- [ ] **Step 4:** `flutter analyze` + `flutter test` 통과.
