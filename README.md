# กฎ 6 ข้อ (six-rules)

Skill สำหรับ coding agent (Claude Code, Codex, claude.ai, ChatGPT) ที่บังคับให้งานแก้โค้ดทุกชิ้นเดินตามลำดับ 1→6
และห้ามรายงานว่า "เสร็จ" จนกว่าทุกข้อจะผ่าน หรือบอกเหตุผลที่ข้าม

1. แตก requirement + เข้าใจ codebase
2. Test + validation — หา safety net ก่อนเขียน
3. เขียน / refactor ตาม pattern เดิมของ repo
4. Debug + security — injection, authorization, ข้อมูลรั่ว, secret, **race condition / idempotency**, edge case, regression
5. Self-review + verify ด้วย output จริง + **security review ก่อน merge / deploy** (`/security-review` ใน Claude Code)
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

1. **เช็คและเขียนในคำสั่งเดียวที่แหล่งข้อมูลจริง (DB / ledger / service ปลายทาง) — ต้องมีเสมอ** — ด่านสุดท้าย ต่อให้ด่านอื่นหลุดก็ทำซ้ำไม่ได้
2. **งานหลายขั้นต้องตามเก็บได้** — ถ้าล่มกลางทาง ต้องเหลือร่องรอยว่าค้างขั้นไหน และทำต่อหรือคืนได้โดยไม่เกิดผลซ้ำ
   (เช่น บันทึกรายการก่อนลงมือ แล้วอัปเดตเมื่อเสร็จ + งาน reconcile) ใช้ status / field ที่ระบบมีอยู่ **ไม่ได้บังคับชื่อหรือลำดับสถานะ**
   **ไม่บังคับใช้ transaction** จะใช้หรือไม่ทำตาม repo (transaction มีต้นทุน: ถือ lock นาน, conflict ต้อง retry)
3. **Lock — ใช้หรือไม่ก็ได้** — ด่านแรก ถูกและเร็ว แต่หมดอายุตามเวลาและหายได้ตอน failover ได้ lock กับตั้งอายุต้องเป็นคำสั่งเดียว (เช่น Redis `SET key token NX PX ttl`)

รายละเอียดทั้งหมดอยู่ใน [`six-rules/references/race-conditions.md`](six-rules/references/race-conditions.md)
ซึ่ง agent จะเปิดอ่านเฉพาะตอนที่งานแตะ state ร่วม ไฟล์หลักจึงไม่ยาวเกินจำเป็น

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

**แนะนำ:** agent จะเลือกเปิด skill เองจากคำอธิบาย งานเล็ก ๆ อาจถูกข้าม ถ้าอยากให้ใช้ทุกครั้ง
เพิ่มบรรทัดนี้ใน `~/.claude/CLAUDE.md` (Claude Code) และ `~/.codex/AGENTS.md` (Codex):

```markdown
- งานที่เขียน / แก้ / refactor / review โค้ดทุกชิ้น ต้องใช้ skill `six-rules` (กฎ 6 ข้อ) ตั้งแต่ก่อนแตะโค้ด และปิดงานด้วย checklist ของมันเสมอ
```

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
