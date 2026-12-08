# กฎ 6 ข้อ (six-rules)

Skill สำหรับ coding agent (Claude Code, Codex, claude.ai, ChatGPT) ที่บังคับให้งานแก้โค้ดทุกชิ้นเดินตามลำดับ 1→6
และห้ามรายงานว่า "เสร็จ" จนกว่าทุกข้อจะผ่าน หรือบอกเหตุผลที่ข้าม

1. แตก requirement + เข้าใจ codebase
2. Test + validation — หา safety net ก่อนเขียน
3. เขียน / refactor ตาม pattern เดิมของ repo
4. Debug + security — injection, authorization, ข้อมูลรั่ว, secret, **race condition / idempotency**, edge case, regression
5. Self-review + verify ด้วย output จริง + **security review ก่อน deploy** (`/security-review` ใน Claude Code)
6. เอกสาร — เท่าที่ต้องมีจริง

ตัว skill อยู่ที่ [`six-rules/SKILL.md`](six-rules/SKILL.md) ไฟล์เดียวใช้ได้ทั้ง Claude และ Codex
(อ้างทั้ง `CLAUDE.md` และ `AGENTS.md`)

## Race condition (ข้อ 2 + 4)

งานที่แตะ state ที่หลาย request แก้พร้อมกันได้ (ยอดเงิน, stock, quota, counter, สถานะ order)
ต้องมี **concurrent test**, **duplicate/replay test** (และ **lock-loss test** ถ้ากันด้วย lock) และต้องตอบได้ว่ากันด้วยกลไกอะไร:

| ปัญหา | ตัวอย่าง | กันด้วย |
|---|---|---|
| Race condition | ผลลัพธ์ขึ้นกับจังหวะที่แต่ละ request ทำงาน | atomic operation แบบมีเงื่อนไข, lock เป็นด่านแรก |
| Lost update | ทั้งสองอ่านยอด 100 หัก 30 กับ 20 แต่เหลือ 80 แทน 50 | atomic update, version check |
| Duplicate processing | รายการเดิมถูกส่งซ้ำแล้วหักเงินซ้ำ | idempotency key + unique index |
| Double spending | ยอดเดียวกันถูกใช้จ่ายได้หลายครั้ง | เช็คและหักใน operation เดียว, conditional state transition |

กันเป็นชั้น ไม่ใช่เลือกอันเดียว:

1. **Lock (เช่น Redis `SET key token NX PX ttl`)** — ด่านแรก ถูกและเร็ว แต่หมดอายุตามเวลาและหายได้ตอน failover
2. **Update แบบมีเงื่อนไขใน DB** — ด่านสุดท้ายที่ต้องมีเสมอ ต่อให้ lock หลุดก็ทำซ้ำไม่ได้
3. **Transaction หรือลำดับขั้นที่ตามเก็บได้** — transaction มีต้นทุน (ถือ lock นาน, conflict ต้อง retry)
   ระบบที่ไม่ใช้ transaction ให้เรียง `pending → ทำรายการ → done` ให้ทุกขั้นทำซ้ำได้ และมีงาน reconcile

## ติดตั้ง

### Claude Code + Codex (เครื่องเดียว ทุกโปรเจค)

```bash
git clone https://github.com/erwinrichford-eng/six-rules.git ~/six-rules
~/six-rules/scripts/install.sh
```

`install.sh` สร้าง symlink ไปที่ `~/.claude/skills/six-rules` (Claude Code) และ `~/.agents/skills/six-rules` (Codex)
ถ้ามีโฟลเดอร์เดิมอยู่จะย้ายไปเก็บที่ `~/.six-rules-backup/<เวลา>/` ก่อน (นอกโฟลเดอร์ skills จะได้ไม่ถูกโหลดซ้ำ) ไม่ลบทิ้ง
อัปเดตกฎทีหลังแค่ `git pull` ไม่ต้องติดตั้งใหม่

ถ้าใช้ `CLAUDE_CONFIG_DIR` หรือ `CODEX_HOME` แบบอื่น ตั้ง env `CLAUDE_SKILLS_DIR` / `AGENTS_SKILLS_DIR` ก่อนรันได้

### claude.ai

```bash
scripts/build-zip.sh   # ได้ dist/six-rules.zip
```

แล้วอัปโหลด `dist/six-rules.zip` ที่ claude.ai → Customize → Skills (ทำทีละบัญชี)

### ChatGPT

ถ้าบัญชีมีเมนู Skills ให้อัปโหลด `dist/six-rules.zip`
ถ้าไม่มี ให้วางเนื้อหา `six-rules/SKILL.md` (ตัดส่วน `---` ด้านบนออก) ไว้ใน Instructions ของ Project

## กฎเฉพาะโปรเจค

ถ้าโปรเจคไหนต้องการรายละเอียดเพิ่ม (ชื่อ collection, คำสั่ง test, deployment) ให้ copy `SKILL.md`
ไปไว้ใน `.claude/skills/six-rules/` และ `.agents/skills/six-rules/` ของ repo นั้นแล้วแก้ตามโปรเจค —
ตัวในโปรเจคจะชนะตัวกลางเมื่อทำงานใน repo นั้น อย่าเอารายละเอียดภายในของโปรเจคขึ้น repo นี้

## License

[MIT](LICENSE)
