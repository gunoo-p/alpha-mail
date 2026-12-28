// Property-based simulation of 100 fake users over several seeds. Only pure
// functions: nothing here calls Gemma. Every expect names seed and user.
import 'dart:convert';
import 'dart:math';

import 'package:alpha_mail/mail/bundle.dart';
import 'package:alpha_mail/mail/importance.dart';
import 'package:alpha_mail/mail/mail.dart';
import 'package:alpha_mail/mail/mail_account.dart';
import 'package:alpha_mail/mail/profile.dart';
import 'package:alpha_mail/mail/search.dart';
import 'package:alpha_mail/mail/tone.dart';
import 'package:alpha_mail/screens/settings.dart';
import 'package:alpha_mail/voice/commands.dart';
import 'package:alpha_mail/voice/reply_draft.dart';
import 'package:flutter_test/flutter_test.dart';

const seeds = [1, 2, 3, 7, 42, 99, 2026];
const userCount = 100;
final now = DateTime(2026, 12, 25, 9);

class FakeUser {
  FakeUser(this.seed, this.index, Random r) : tag = 'seed=$seed user=$index' {
    final n = r.nextInt(3) + 1;
    for (var i = 0; i < n; i++) {
      accounts.add(_account(r, i));
    }
    name = _name(r);
    settings = AppSettings(
      fullName: name,
      affiliation: r.nextBool() ? '' : pick(r, ['경영지원팀', ' 개발 ', '', '😀팀']),
      phone: pick(r, ['', '010-1234-5678', ' ']),
      phoneInSignature: r.nextBool(),
      closing: pick(r, ['thanks', 'wish', 'none', 'zzz']),
      signOff: pick(r, ['deurim', 'ollim', 'none', '?']),
    );
    final count = r.nextInt(61);
    for (var i = 0; i < count; i++) {
      mails.add(_mail(r));
    }
    for (var i = 0; i < 12; i++) {
      spoken.add(_said(r));
    }
  }

  final int seed, index;
  final String tag;
  final accounts = <MailAccount>[];
  late final String name;
  late final AppSettings settings;
  final mails = <Mail>[];
  final spoken = <String>[];
  static var _uid = 0;

  MailAccount _account(Random r, int i) {
    final id = pick(r, ['kim', 'Park.MinJi', 'a+tag', 'x' * 120, 'U$index$i']);
    switch (r.nextInt(3)) {
      case 0:
        return MailAccount(id, 'pw');
      case 1:
        return MailAccount.google('$id@Gmail.com', 'tok');
      default:
        return MailAccount.outlook('$id@outlook.com', 'tok');
    }
  }

  String _name(Random r) {
    const syl = '김이박최정강조윤장임건우민서연지수';
    final len = r.nextInt(5);
    if (r.nextInt(8) == 0) return pick(r, [' ', 'Gunwoo Park', ' 박 건우 ', '😀']);
    return String.fromCharCodes([
      for (var i = 0; i < len; i++) syl.codeUnitAt(r.nextInt(syl.length)),
    ]);
  }

  Mail _mail(Random r) {
    final subject = switch (r.nextInt(8)) {
      0 => '',
      1 => '😀 점심 ☕ 약속 🎉',
      2 => 'Re: Re: 견적서',
      3 => 'RE: 회의',
      4 => '가' * 3000,
      5 => '(광고) 할인',
      _ => '제목 ${r.nextInt(99)}',
    };
    final body = switch (r.nextInt(4)) {
      0 => '',
      1 => '본문 ' * 20000,
      _ => '안녕하세요 https://x.co/${r.nextInt(99)} 본문입니다.',
    };
    final acc = accounts[r.nextInt(accounts.length)];
    final sender = pick(r, [
      'news@a.com',
      'ci@github.com',
      'MiNji@Naver.com',
      '',
    ]);
    final date = r.nextInt(6) == 0
        ? null
        : now.add(Duration(minutes: r.nextInt(400000) - 380000));
    return Mail(
      pick(r, ['', '김민지', 'GitHub', '😀']),
      subject,
      body,
      '0:10',
      '',
      account: r.nextInt(10) == 0 ? null : acc,
      uid: ++_uid,
      sender: sender,
      address: sender,
      senderAddress: sender,
      bulk: r.nextBool(),
      flagged: r.nextInt(10) == 0,
      seen: r.nextBool(),
      date: date,
      folder: MailFolder.values[r.nextInt(MailFolder.values.length)],
    );
  }

  String _said(Random r) {
    const cmds = ['그만', '다음', '이전', '보내', '취소', '다시', '답장', '멈춰'];
    return switch (r.nextInt(6)) {
      0 => '',
      1 => spaced(pick(r, cmds), r),
      2 => '음 어 ${pick(r, cmds)} 그 ${pick(r, cmds)}',
      3 => garbage(r),
      4 => '매일 ${pick(r, cmds)}',
      _ => '${pick(r, cmds)}${pick(r, ['', '요', '해줘', '.', '?'])}',
    };
  }
}

T pick<T>(Random r, List<T> l) => l[r.nextInt(l.length)];

String spaced(String s, Random r) =>
    s.split('').join(r.nextBool() ? ' ' : '  ');

String garbage(Random r) {
  const pool = [
    '{',
    '}',
    '[',
    ']',
    '"',
    '===',
    '\n',
    ' ',
    '😀',
    '가',
    '나',
    'a',
    'Z',
    '\\',
    ':',
    ',',
    'action',
    '[시간]',
    '**',
    '`',
    '#',
    '@',
    'https://x.y',
    '0',
    '-',
    '1.',
    '\t',
    '\u0000',
    '한글',
    '[라벨] 질문?',
  ];
  return [for (var i = r.nextInt(40); i > 0; i--) pick(r, pool)].join();
}

void forUsers(int seed, void Function(FakeUser u, Random r) body) {
  final r = Random(seed);
  for (var i = 0; i < userCount; i++) {
    body(FakeUser(seed, i, r), r);
  }
}

int count(String s, String sub) => sub.isEmpty ? 0 : sub.allMatches(s).length;

void main() {
  for (final seed in seeds) {
    group('가짜 사용자 $userCount명 seed=$seed', () {
      test('서명 붙이고 떼기', () {
        forUsers(seed, (u, r) {
          final sig = signatureOf(u.settings);
          for (final b in ['', '본문', '본문\n\n', '  앞공백 본문 \n', '줄1\n줄2', '😀']) {
            // A body already ending in the signature is kept once by design.
            if (sig.isNotEmpty && b.trimRight().endsWith(sig)) continue;
            final w = withSignature(b, sig);
            final back = stripSignature(w, sig);
            expect(
              back,
              sig.isEmpty ? b : b.trimRight(),
              reason: '${u.tag} sig="$sig" b="$b"',
            );
            expect(
              count(w, sig),
              sig.isEmpty ? 0 : 1,
              reason: '${u.tag} 서명 중복 b="$b"',
            );
            expect(withSignature(w, sig), w, reason: '${u.tag} 두 번 붙임');
          }
        });
      });

      test('addDictation은 서명을 중복하지 않음', () {
        forUsers(seed, (u, r) {
          final sig = signatureOf(u.settings);
          for (final said in u.spoken) {
            if (said.contains('드림') || said.contains(sig) && sig.isNotEmpty) {
              continue;
            }
            final text = withSignature('안녕하세요.\n본문', sig);
            final out = addDictation(text, said, sig);
            expect(
              count(out, sig),
              sig.isEmpty ? 0 : 1,
              reason: '${u.tag} said="$said" out="$out"',
            );
            if (sig.isNotEmpty) {
              expect(
                out.endsWith(sig),
                true,
                reason: '${u.tag} 서명이 끝에 남아야 함 said="$said"',
              );
            }
            // 서명을 지운 글에는 서명을 되살리지 않음
            final bare = addDictation('본문', said, sig);
            expect(count(bare, sig), 0, reason: '${u.tag} 서명 되살림 said="$said"');
          }
        });
      });

      test('bundle: 모든 메일이 정확히 한 묶음에', () {
        forUsers(seed, (u, r) {
          final groups = bundle(u.mails);
          final flat = [for (final g in groups) ...g];
          expect(flat.length, u.mails.length, reason: '${u.tag} 개수');
          expect(
            {for (final m in flat) m.uid}.length,
            u.mails.length,
            reason: '${u.tag} 중복/누락',
          );
          expect(
            groups.every((g) => g.isNotEmpty),
            true,
            reason: '${u.tag} 빈 묶음',
          );
          for (final g in groups.where((g) => g.length > 1)) {
            expect(g.length >= 3, true, reason: '${u.tag} 3건 미만 묶음');
            expect(
              g.every((m) => m.bulk && m.sender == g.first.sender),
              true,
              reason: '${u.tag} 다른 보낸이 섞임',
            );
            expect(bundleName(g), isA<String>(), reason: '${u.tag} bundleName');
          }
        });
      });

      test('readOrder: 광고 표시 메일을 뺀 순열', () {
        forUsers(seed, (u, r) {
          final out = readOrder(u.mails);
          final expected = [
            for (final m in u.mails)
              if (mailKind(m) != MailKind.ad) m.uid,
          ]..sort();
          expect(
            [for (final m in out) m.uid]..sort(),
            expected,
            reason: '${u.tag} 순열 아님',
          );
          final kinds = [for (final m in out) mailKind(m).index];
          expect([...kinds]..sort(), kinds, reason: '${u.tag} 종류 순서');
        });
      });

      test('mergeFound: 한도·중복·최신순', () {
        forUsers(seed, (u, r) {
          final per = <List<Mail>>[];
          for (var i = 0; i < u.accounts.length; i++) {
            per.add([
              for (final m in u.mails)
                if (m.uid! % u.accounts.length == i) m,
            ]);
          }
          final limit = r.nextInt(15);
          final out = mergeFound(per, limit: limit);
          expect(out.length <= limit, true, reason: '${u.tag} limit=$limit');
          final keys = [for (final m in out) m.uid];
          expect(keys.toSet().length, keys.length, reason: '${u.tag} 중복');
          for (var i = 1; i < out.length; i++) {
            final a = out[i - 1].date ?? DateTime(0);
            final b = out[i].date ?? DateTime(0);
            expect(a.isBefore(b), false, reason: '${u.tag} 최신순 아님 i=$i');
          }
        });
      });

      test('fillBlank는 그 빈칸을 없앰', () {
        forUsers(seed, (u, r) {
          for (final said in u.spoken) {
            for (final label in ['시간', '날짜 2', '😀']) {
              final text = '내일 [$label]까지 보내겠습니다. [$label] 또 [다른]';
              final out = fillBlank(text, label, said);
              expect(
                blanksIn(out).contains('[$label]'),
                false,
                reason: '${u.tag} said="$said" out="$out"',
              );
              expect(
                blanksIn(out).contains('[다른]'),
                true,
                reason: '${u.tag} 다른 빈칸 사라짐',
              );
            }
          }
        });
      });

      test('명령 해석은 던지지 않고 띄어쓰기에 강함', () {
        forUsers(seed, (u, r) {
          for (final said in [...u.spoken, garbage(r), '']) {
            final spoken = pick(
              r,
              u.mails.isEmpty ? [''] : [for (final m in u.mails) m.body],
            );
            expect(
              () => parseIntent(said),
              returnsNormally,
              reason: '${u.tag} parseIntent "$said"',
            );
            expect(
              () => parseReplyDraft(said),
              returnsNormally,
              reason: '${u.tag} parseReplyDraft',
            );
            expect(
              () => parseVerdict(said),
              returnsNormally,
              reason: '${u.tag} parseVerdict',
            );
            expect(
              () => quickCommand(said),
              returnsNormally,
              reason: '${u.tag} quick',
            );
            expect(
              () => quickCommand(said, confirming: true),
              returnsNormally,
              reason: '${u.tag} quick c',
            );
            expect(
              () => commandInEcho(said, spoken),
              returnsNormally,
              reason: '${u.tag} echo',
            );
            expect(
              () => isEcho(said, spoken),
              returnsNormally,
              reason: '${u.tag} isEcho',
            );
            expect(
              () => deleteAnswer(said),
              returnsNormally,
              reason: '${u.tag} deleteAnswer',
            );
            expect(
              () => bundleAnswer(said),
              returnsNormally,
              reason: '${u.tag} bundleAnswer',
            );
            expect(
              () => isDontKnow(said),
              returnsNormally,
              reason: '${u.tag} dontknow',
            );
            expect(
              () => isFiller(said),
              returnsNormally,
              reason: '${u.tag} filler',
            );
          }
          for (final (word, q) in [
            ('그만', Quick.stop),
            ('멈춰', Quick.stop),
            ('다음', Quick.next),
            ('이전', Quick.previous),
          ]) {
            expect(
              quickCommand(spaced(word, r)),
              q,
              reason: '${u.tag} 띄어쓴 $word',
            );
          }
          for (final (word, q) in [
            ('보내', Quick.send),
            ('취소', Quick.cancel),
            ('다시', Quick.again),
          ]) {
            expect(
              quickCommand(spaced(word, r), confirming: true),
              q,
              reason: '${u.tag} 띄어쓴 $word',
            );
            expect(
              quickCommand(word),
              isNull,
              reason: '${u.tag} 확인 중이 아닌데 $word',
            );
          }
          // 읽는 글에 들어 있는 말은 명령이 아님
          expect(
            commandInEcho('이만큼 그 만 읽는', '이만큼 그만큼 읽는 글'),
            isNull,
            reason: '${u.tag} 읽는 글 속 그만',
          );
        });
      });

      test('parseIntent: 올바른 JSON은 값을 지킴', () {
        forUsers(seed, (u, r) {
          final json = jsonEncode({
            'action': pick(r, [for (final a in IntentAction.values) a.name]),
            'count': pick(r, [0, -1, 1, 50, 51, 'x', null, 1.5]),
            'mails': pick(r, [
              [0, 1, 'a'],
              'x',
              null,
              [-5, 999],
            ]),
            'content': pick(r, ['', '  ', '안녕', 3, null]),
            'from': pick(r, ['', ' 김 ', 5, null]),
            'keywords': pick(r, [
              ['a', '', 'b', 'c', 'd'],
              'x',
              null,
            ]),
            'aroundDaysAgo': pick(r, [0, -1, 5, 99999, 1e30, 'x']),
            'newerThanDays': pick(r, [7, 3651, 3650]),
          });
          final i = parseIntent('앞말 $json 뒷말');
          expect(i, isNotNull, reason: '${u.tag} $json');
          if (i!.count != null) {
            expect(
              i.count! > 0 && i.count! <= 50,
              true,
              reason: '${u.tag} count',
            );
          }
          final q = i.query;
          if (q != null) {
            expect(q.keywords.length <= 3, true, reason: '${u.tag} keywords');
            expect(q.isEmpty, false, reason: '${u.tag} 빈 질의가 남음');
          }
          expect(
            pickMails(u.mails, i.mails ?? []).length <= u.mails.length,
            true,
            reason: '${u.tag} pickMails',
          );
        });
      });

      test('replySubject는 Re:를 쌓지 않음', () {
        forUsers(seed, (u, r) {
          for (final m in u.mails) {
            final once = replySubject(m.subject);
            expect(
              replySubject(once),
              once,
              reason: '${u.tag} 멱등 "${m.subject}"',
            );
            expect(
              once,
              m.subject.toLowerCase().startsWith('re:')
                  ? m.subject
                  : 'Re: ${m.subject}',
              reason: '${u.tag} 쌓임 "${m.subject}"',
            );
          }
        });
      });

      test('이름·서명·인사·받는 사람은 빈 입력에도 안 던짐', () {
        forUsers(seed, (u, r) {
          expect(() => callName(u.name), returnsNormally, reason: u.tag);
          expect(
            callName(u.name).length <= u.name.trim().length ||
                u.name.contains(' '),
            true,
            reason: '${u.tag} callName 길이',
          );
          expect(
            replyGreeting(u.settings),
            startsWith('안녕하세요.'),
            reason: u.tag,
          );
          expect(
            () => buildSignature(fullName: ''),
            returnsNormally,
            reason: u.tag,
          );
          expect(buildSignature(fullName: '  '), '', reason: u.tag);
          expect(
            signatureOf(u.settings).startsWith(' '),
            false,
            reason: '${u.tag} 서명 앞공백',
          );
          expect(
            closingPhrase(u.settings.closing),
            isA<String>(),
            reason: u.tag,
          );
          for (final m in [null, ...u.mails]) {
            for (final a in [
              '',
              u.accounts.first.address,
              m?.address ?? '',
              'a@b.com',
              'reply+AO2YXBabcdefghijklmnop@reply.github.com',
            ]) {
              expect(
                () => recipientForSpeech(a, answering: m),
                returnsNormally,
                reason: '${u.tag} addr="$a"',
              );
              expect(
                () => replyElsewhereWarning(a, m),
                returnsNormally,
                reason: '${u.tag} warn addr="$a"',
              );
              if (a.isNotEmpty && count(a, '@') == 1) {
                final s = recipientForSpeech(a, answering: m);
                expect(s.isNotEmpty, true, reason: '${u.tag} 빈 낭독 addr="$a"');
                expect(
                  s.contains('@'),
                  false,
                  reason: '${u.tag} 골뱅이 그대로 addr="$a"',
                );
              }
            }
          }
          expect(
            () => bundleName(
              [for (final m in u.mails.take(3)) m].isEmpty
                  ? [mockMails.first]
                  : u.mails.take(3).toList(),
            ),
            returnsNormally,
            reason: u.tag,
          );
        });
      });

      test('MailQuery 검색', () {
        forUsers(seed, (u, r) {
          final q = MailQuery.fromJson({
            'from': pick(r, [null, '', '김민지', 'github', ' 😀 ', 'a"b']),
            'aroundDaysAgo': pick(r, [null, 0, 3, 20, 3650, 4000, -2]),
            'newerThanDays': pick(r, [null, 1, 30]),
            'olderThanDays': pick(r, [null, 1, 400]),
            'keywords': [
              for (var i = r.nextInt(6); i > 0; i--)
                pick(r, ['', '견적', 'Re:', '"', '😀', '한글 공백', 'a\nb']),
            ],
          });
          expect(q.describe().isNotEmpty, true, reason: '${u.tag} describe');
          expect(
            () => q.toSearch(now),
            returnsNormally,
            reason: '${u.tag} toSearch',
          );
          expect(
            () => q.toSearch(now, withKeywords: false),
            returnsNormally,
            reason: '${u.tag} toSearch nokw',
          );
          expect(() => q.range(now), returnsNormally, reason: u.tag);
          for (final m in u.mails) {
            expect(
              () => q.matches(m),
              returnsNormally,
              reason: '${u.tag} matches',
            );
          }
          final found = narrowByBody(u.mails, r.nextInt(300), q);
          expect(
            found.mails.length <= searchShown,
            true,
            reason: '${u.tag} narrow',
          );
          final res = (
            mails: u.mails.take(r.nextInt(12)).toList(),
            total: r.nextInt(400),
            tooMany: r.nextBool(),
            failed: [for (var i = r.nextInt(3); i > 0; i--) 'x'],
            accounts: r.nextInt(4),
          );
          expect(
            searchReply(res, q).isNotEmpty,
            true,
            reason: '${u.tag} searchReply $res',
          );
        });
      });

      test('초안·말투 검사는 던지지 않음', () {
        forUsers(seed, (u, r) {
          for (final raw in [
            ...u.spoken,
            garbage(r),
            garbage(r),
            '\n===\n[a] b?',
            '[a]\n===\n[a] 질문',
          ]) {
            expect(
              () => replyDraftProblem(parseReplyDraft(raw)),
              returnsNormally,
              reason: '${u.tag} raw="$raw"',
            );
            expect(
              () => draftProblem(raw),
              returnsNormally,
              reason: '${u.tag} draft',
            );
            expect(
              () => toneNoteProblem(raw),
              returnsNormally,
              reason: '${u.tag} tone',
            );
            final d = parseReplyDraft(raw);
            if (d != null) {
              // 파싱된 빈칸은 본문에서 fillBlank로 반드시 채워져야 함
              var text = d.text;
              for (final b in d.blanks) {
                text = fillBlank(text, b.label, '값');
              }
              expect(
                [for (final b in d.blanks) '[${b.label}]'].any(text.contains),
                false,
                reason:
                    '${u.tag} 빈칸이 남음 raw="$raw" text="${d.text}" blanks=${[for (final b in d.blanks) b.label]}',
              );
            }
          }
          expect(draftProblem('x' * 700), '너무 김', reason: u.tag);
          expect(draftProblem(''), isNotNull, reason: u.tag);
          expect(toneNoteProblem('가' * 101), isNotNull, reason: u.tag);
          expect(toneNoteProblem('a@b.com'), isNotNull, reason: u.tag);
          expect(
            toneNoteProblem('연락처 ０１０'),
            isNotNull,
            reason: '${u.tag} 전각 숫자',
          );
        });
      });

      test('importancePrompt·intentPrompt·replyPrompt는 던지지 않음', () {
        forUsers(seed, (u, r) {
          for (final m in u.mails.take(10)) {
            expect(
              () => importancePrompt(m),
              returnsNormally,
              reason: '${u.tag} importance',
            );
            expect(
              () => replyPrompt(m, u.spoken.first),
              returnsNormally,
              reason: '${u.tag} reply',
            );
          }
          expect(
            () => intentPrompt(
              u.spoken.first,
              mails: u.mails.take(20).toList(),
              unread: u.mails.length,
              reading: r.nextBool(),
              now: now,
            ),
            returnsNormally,
            reason: '${u.tag} intentPrompt',
          );
        });
      });
    });
  }

  group('알려진 경계 입력', () {
    test('replySubject: 앞공백 있는 Re:', () {
      expect(replySubject(' Re: 견적서'), ' Re: 견적서');
      expect(replySubject('회신: 견적서'), '회신: 견적서');
    });

    test('replySubject: 회신/Fwd 접두어는 건드리지 않음', () {
      expect(replySubject('RE: x'), 'RE: x');
      expect(replySubject('re:x'), 're:x');
    });

    test('toneNoteProblem: 전각 숫자는 숫자로 침', () {
      expect(toneNoteProblem('０１０'), isNotNull);
    });
  });
}
