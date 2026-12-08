---
name: six-rules
description: กฎ 6 ข้อ — the required workflow gate for any code change. Use whenever the task involves writing, refactoring, fixing, or reviewing code (a bug fix, new feature, new module, dependency bump, security fix, migration). Walks rule 1→6 in order — understand, test/validate, write, debug+security (including race conditions, duplicate/replayed requests, lost updates and double spending, with concurrent + replay tests), self-review+verify (with a security review such as /security-review before any deploy), docs — and blocks reporting "done" until every applicable rule is satisfied or explicitly waived with a stated reason. Not for pure questions, code reading, or explanations.
---

# กฎ 6 ข้อ

Gate สำหรับงานแก้โค้ดทุกชิ้น ทำตามลำดับ 1→6 ห้ามข้ามไปข้อหลังก่อนปิดข้อหน้า

**ข้อไหนไม่เกี่ยวกับงานนี้ ให้บอกออกมาว่าข้ามเพราะอะไร — ห้ามเงียบ ๆ ข้าม**

รายงานผลด้วย checklist ท้ายไฟล์นี้เสมอ

---

## 1 — แตก req + เข้าใจ codebase

ก่อนแตะโค้ดสักบรรทัด:

- อ่าน `CLAUDE.md` / `AGENTS.md` / `README` / ADR ของ repo เฉพาะส่วนที่เกี่ยวกับพื้นที่ที่จะแก้
- แตกความต้องการเป็นข้อ ๆ แยก **"สิ่งที่ขอ"** ออกจาก **"สิ่งที่เดาเอง"** — ถ้ากำกวมและตีความคนละแบบให้ผลต่างกันมาก ให้ถามก่อน ถ้าตีความแบบไหนก็ได้ผลใกล้เคียงกัน ให้เลือกเองแล้วบอกว่าเลือกอะไร
- **หา pattern เดิมที่ทำเรื่องเดียวกันอยู่แล้ว แล้วอ่านให้จบก่อนเขียนใหม่** — โค้ดใหม่ควรเป็นการ mirror ของที่มี ไม่ใช่ประดิษฐ์ทางใหม่ขนานกัน
- ถ้ามีโครงสร้างซ้ำ ๆ หลายตัว (model/service/handler ที่ชื่อคล้ายกัน) เช็คให้แน่ว่าจะแตะ **ตัวไหน** และตัวอื่นทำหน้าที่ต่างกันยังไง
- ประเมิน impact: ใครเรียกโค้ดนี้ รันในบริบทไหน (env / service / job) และ config อะไรที่เปลี่ยนพฤติกรรมมันได้
- ระบุ **state ที่หลาย request แก้พร้อมกันได้** (ยอดเงิน, stock, quota, counter, สถานะ order) และจุดที่ request อาจถูกส่งซ้ำ (retry, กดซ้ำ, webhook, queue) — ถ้ามี ข้อ 2 และ 4 ต้องครอบเรื่อง race condition ด้วย → อ่าน [references/race-conditions.md](references/race-conditions.md) ก่อนทำข้อ 2
- ถ้ามีมากกว่าหนึ่งแนวทาง เทียบสั้น ๆ แล้ว **เลือกมาหนึ่ง** พร้อมเหตุผล ไม่ต้องแจกแจงทุกทางเลือกให้เลือกเอง

**ปิดข้อ 1 ได้เมื่อ:** บอกได้ว่าจะแก้ไฟล์ไหน ตรงไหน ตาม pattern ของอะไร และกระทบใครบ้าง

## 2 — Test + Validation

หา safety net **ก่อน** เขียน ไม่ใช่หลังเขียน

**อย่าเชื่อว่า `npm test` / `pytest` / CI = มี coverage จริง** เปิดดูก่อนว่ามันรันอะไรจริง ๆ บาง repo test script เป็นแค่ lint guard หรือ placeholder ที่ `exit 0`

ไล่หาตามลำดับนี้:

1. **มี test suite จริงไหม** — ถ้ามี รันของเดิมให้ผ่านก่อนแก้ (baseline) แล้วเพิ่ม case ที่ครอบสิ่งที่กำลังแก้
2. **ไม่มี test แต่มี validation อื่น** — type-check, build, syntax check (`node --check`, `tsc --noEmit`, `python -m py_compile`), lint, schema/JSON/YAML validate, `docker build`
3. **ไม่มีทั้งคู่** — เขียน scratch script รัน logic ด้วย input จริงหรือ mock ที่เหมือนของจริง แล้วเอา output มาเทียบกับที่คาด (วางไว้นอก repo เช่น temp/scratch directory)

**ถ้างานแตะ state ที่หลาย request แก้ร่วมกันได้** ต้องมี **concurrent test** และ **duplicate/replay test** (และ **lock-loss test** ถ้ากันด้วย lock) รันซ้ำหลายรอบกับ storage จริงหรือ instance ทดสอบ — ถ้ารันในเครื่องนี้ไม่ได้ ให้เขียน test / ขั้นตอนไว้และรายงานว่ายังไม่ได้รัน วิธีเขียนอยู่ใน [references/race-conditions.md](references/race-conditions.md)

**ถ้าไม่มีทางรัน validation ได้เลย** ให้พูดตรง ๆ ว่าตรวจด้วยตาอย่างเดียว **ห้ามเคลมว่า verify แล้ว**

**ปิดข้อ 2 ได้เมื่อ:** ระบุได้ว่าจะใช้คำสั่งไหนพิสูจน์ว่างานถูก และคำสั่งนั้นรันได้จริงในเครื่องนี้

## 3 — เขียน / refactor

- **ตาม pattern เดิมของ repo** — naming, ความหนาแน่นของ comment, error handling, สไตล์ async/callback ที่ไฟล์นั้นใช้อยู่ ให้โค้ดใหม่อ่านกลืนกับของเดิม ไม่ใช่กลืนกับความชอบส่วนตัว
- **ห้ามเพิ่ม dependency ถ้าไม่จำเป็นจริง ๆ** ถ้าจำเป็น: บอกเหตุผล, ตรวจว่า package **มีอยู่จริง** (อย่าเดาชื่อ — package hallucination คือช่อง supply-chain), เช็ค license/ขนาด/วันอัปเดตล่าสุด
- แก้ให้ตรงขอบเขตที่ขอ — เจอปัญหาอื่นระหว่างทางให้ **บอก** ไม่ใช่แก้พ่วงไปเงียบ ๆ
- ใช้ helper/utility ที่ repo มีอยู่แล้ว แทนการเขียนซ้ำ (format ตัวเลข, จัดการวันที่, logging, HTTP client)
- อย่าแตะกลไกที่เปราะและไม่เกี่ยวกับงาน (shutdown/lifecycle, retry, transaction boundary) ถ้าไม่ได้ตั้งใจจะแก้มัน

**ปิดข้อ 3 ได้เมื่อ:** diff อ่านแล้วแยกไม่ออกว่าใครเขียน และไม่มี dependency ใหม่ที่ไม่ได้อธิบาย

## 4 — Debug + security

- **Injection** — input ทุกตัวที่ไปถึง query/shell/template ต้อง validate type + shape ก่อน (SQL/NoSQL injection, command injection, path traversal) ทำตาม defense pattern ที่ repo ใช้อยู่ อย่าประดิษฐ์ใหม่
- **Authorization ไม่ใช่แค่ authentication** — login ผ่านแล้วยังต้องเช็คว่า user คนนี้มีสิทธิ์เห็น/แก้ resource **ตัวนี้** ไหม (ownership / scope / tenant) นี่คือช่องที่พลาดบ่อยที่สุด
- **ข้อมูลรั่ว** — error response ห้ามคาย stack trace, connection string, internal id, PII; log ห้ามมี credential/token
- **Secret** — ห้าม hardcode key/password/token ลงโค้ด และเช็คว่าไม่มีอันไหนหลุดเข้า diff
- **Race condition / ทำซ้ำ** — ทุกจุดที่ อ่าน → คำนวณ → เขียน state ร่วม ต้องตอบได้ว่า "ถ้า 2 request มาพร้อมกัน หรือ request เดิมมาซ้ำ จะเกิดอะไร" (race condition, lost update, duplicate processing, double spending) หลักที่ห้ามพลาด:
  - **ด่านสุดท้ายต้องอยู่ที่แหล่งข้อมูลจริงเสมอ** (DB / ledger / service ปลายทาง) — เช็คและเขียนในคำสั่งเดียว เช่น update แบบมีเงื่อนไข (`balance >= amt`, `status = 'pending'`) หรือ unique key — ถ้ายอดห้ามติดลบ `$inc` / `balance - x` เปล่า ๆ ไม่พอ
  - **งานหลายขั้นต้องตามเก็บได้** — ล่มกลางทางแล้วต้องรู้ว่าค้างขั้นไหน และทำต่อหรือคืนได้โดยไม่เกิดผลซ้ำ (ใช้ status / field ที่ repo มีอยู่ ไม่ต้องตั้งชุดสถานะใหม่) หรือใช้ transaction ถ้า repo ใช้อยู่ — **ไม่บังคับ transaction** และถ้า repo ตั้งใจไม่ใช้ ห้ามเพิ่มเอง
  - **lock เป็นแค่ด่านแรก (ใช้หรือไม่ก็ได้)** — หมดอายุตามเวลาและหายได้ ได้ lock กับตั้งอายุต้องเป็นคำสั่งเดียว (เช่น Redis `SET NX PX`) และอ่านสถานะใหม่หลังได้ lock
  - กลไกครบ ตัวอย่าง SQL / Mongo / Redis และ pattern ที่ห้ามใช้: [references/race-conditions.md](references/race-conditions.md)
- **Edge case** — null/undefined/empty, ค่าติดลบ, ตัวเลขล้น, timezone, input ที่ยาวผิดปกติ (concurrent write ดูหัวข้อ race condition ด้านบน)
- **Placeholder** — กวาดหา `TODO`, `FIXME`, `XXX`, ค่า mock/hardcode ที่ลืมไว้
- **Regression** — รัน validation จากข้อ 2 อีกรอบหลังแก้เสร็จ และไล่ดู **caller ทั้งหมด** ของทุกอย่างที่เปลี่ยน signature/behavior

**ปิดข้อ 4 ได้เมื่อ:** ตอบได้ว่า input ทุกตัว validate ที่ไหน ใครมีสิทธิ์เรียก state ที่แก้พร้อมกันได้กันด้วยกลไกอะไร (ด่านสุดท้ายที่แหล่งข้อมูลจริง; งานหลายขั้นตามเก็บได้; lock ถ้ามี) test พร้อมกัน + ส่งซ้ำผ่าน และ regression ผ่าน

## 5 — PR + self-review + verify

- `git diff` แล้วอ่านเองทีละ hunk **เหมือนเป็น reviewer คนอื่น** — หา debug code ที่ลืมลบ, การแก้ที่หลุดขอบเขต, comment ที่อธิบายของที่ไม่มีแล้ว
- `git status` — เช็คว่าไม่มีไฟล์แปลกปลอมติดมา (scratch script, `.DS_Store`, log, `.env`)
- **verify end-to-end จริง ๆ ไม่ใช่แค่ "โค้ดดูถูก"** — รันคำสั่งจากข้อ 2 แล้วเอา **output จริง** มาแสดง ถ้าพัง บอกว่าพังพร้อม output อย่ากลบ อย่าสรุปว่าผ่านทั้งที่ยังไม่ได้รัน
- ทำตาม release convention ของ repo ถ้ามี (version bump, changelog entry, commit message format)
- **Security review ก่อน deploy (บังคับ)** — ก่อน merge หรือ push เข้า branch ที่ trigger deploy และก่อนสั่ง deploy ต้องรัน security review บน diff ทั้งหมด (ตอนเปิด PR / draft จะรันก่อนก็ได้ ไม่บังคับ): Claude Code ใช้ `/security-review`; Codex ใช้ `/review` แล้วสั่งให้เน้น security; เครื่องมืออื่นที่ไม่มีคำสั่งนี้ ให้ไล่ checklist ข้อ 4 ทั้งหมดบน diff อีกรอบ — finding ทุกข้อต้อง **แก้** หรือ **อธิบายว่าทำไมไม่ใช่ปัญหา** ห้ามปล่อยค้าง ถ้ายังไม่ได้รันหรือยังมี finding ค้าง ห้ามบอกว่าพร้อม merge / deploy
- เตรียม commit message / PR draft ให้ **แต่อย่า commit หรือ push เองถ้าไม่ได้สั่ง** — เช็คด้วยว่าอยู่ branch ไหน และ push ไป branch นั้นจะ trigger deploy อะไรไหม

**ปิดข้อ 5 ได้เมื่อ:** อ่าน diff เองครบแล้ว มี output จริงจากการ verify (ถ้างานนี้จะ merge / deploy: รัน security review แล้วไม่มี finding ค้าง) และ commit/PR พร้อมรอคำสั่ง

## 6 — เอกสาร

อัปเดตเท่าที่งานนั้นต้องมีจริง **ไม่ต้องเขียนเผื่อ** และไม่ต้องสร้างไฟล์ใหม่ถ้าที่มีอยู่รองรับได้:

- **ADR / design note** — ตัดสินใจเชิงสถาปัตยกรรมหรือ security posture ที่คนอื่นต้องรู้ **เหตุผล** ไม่ใช่แค่ผลลัพธ์
- **Migration note** — เปลี่ยน API contract / schema / auth requirement ที่ฝั่งเรียกต้องแก้ตาม
- **CHANGELOG** — พฤติกรรมที่ผู้ใช้หรือ integrator สังเกตเห็นได้
- **CLAUDE.md / AGENTS.md / README** — convention ใหม่, โครงสร้างใหม่, คำสั่งใหม่ ที่คนมาทีหลัง (หรือ agent) ต้องรู้
- **API spec** (OpenAPI/GraphQL schema) — ถ้าแก้ endpoint ที่อยู่ใน spec
- **i18n** — key ใหม่ต้องครบทุก locale ที่ repo รองรับ

**ปิดข้อ 6 ได้เมื่อ:** ตอบได้ว่าเอกสารไหนต้องแก้และแก้แล้ว หรือไม่มีอันไหนต้องแก้เพราะอะไร

---

## รูปแบบรายงานตอนจบ

ปิดงานด้วย checklist นี้เสมอ — `[x]` ทำแล้ว, `[-]` ข้ามพร้อมเหตุผล, `[!]` ทำไม่ได้/ติดปัญหา

```
กฎ 6 ข้อ
[x] 1 เข้าใจ req + codebase — <แก้อะไร ตาม pattern ไหน กระทบใคร>
[x] 2 test/validation      — <คำสั่งที่รัน + ผล, รวม concurrent/replay test ถ้าแตะ state ร่วม>
[x] 3 เขียน/refactor        — <ตาม pattern เดิม, dependency ใหม่: ไม่มี>
[x] 4 debug + security     — <input validation, authz, race/idempotency กันด้วยอะไร, edge case, regression>
[x] 5 self-review + verify — <อ่าน diff แล้ว, output จริง, /security-review: ผล + finding ที่แก้ (หรือ ยังไม่ถึงขั้น merge / deploy), commit พร้อม>
[-] 6 เอกสาร               — ไม่ต้องแก้ เพราะ <เหตุผล>
```

ถ้ามี `[!]` แม้ข้อเดียว **ห้ามรายงานว่างานเสร็จ** — บอกว่าติดอะไรและเหลืออะไร
