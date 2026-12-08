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
- ระบุ **state ที่หลาย request แก้พร้อมกันได้** (ยอดเงิน, stock, quota, counter, สถานะ order) และจุดที่ request อาจถูกส่งซ้ำ (retry, กดซ้ำ, webhook, queue) — ถ้ามี ข้อ 2 และ 4 ต้องครอบเรื่อง race condition ด้วย
- ถ้ามีมากกว่าหนึ่งแนวทาง เทียบสั้น ๆ แล้ว **เลือกมาหนึ่ง** พร้อมเหตุผล ไม่ต้องแจกแจงทุกทางเลือกให้เลือกเอง

**ปิดข้อ 1 ได้เมื่อ:** บอกได้ว่าจะแก้ไฟล์ไหน ตรงไหน ตาม pattern ของอะไร และกระทบใครบ้าง

## 2 — Test + Validation

หา safety net **ก่อน** เขียน ไม่ใช่หลังเขียน

**อย่าเชื่อว่า `npm test` / `pytest` / CI = มี coverage จริง** เปิดดูก่อนว่ามันรันอะไรจริง ๆ บาง repo test script เป็นแค่ lint guard หรือ placeholder ที่ `exit 0`

ไล่หาตามลำดับนี้:

1. **มี test suite จริงไหม** — ถ้ามี รันของเดิมให้ผ่านก่อนแก้ (baseline) แล้วเพิ่ม case ที่ครอบสิ่งที่กำลังแก้
2. **ไม่มี test แต่มี validation อื่น** — type-check, build, syntax check (`node --check`, `tsc --noEmit`, `python -m py_compile`), lint, schema/JSON/YAML validate, `docker build`
3. **ไม่มีทั้งคู่** — เขียน scratch script รัน logic ด้วย input จริงหรือ mock ที่เหมือนของจริง แล้วเอา output มาเทียบกับที่คาด (วางไว้นอก repo เช่น temp/scratch directory)

**ถ้างานแตะ state ที่หลาย request แก้ร่วมกันได้** (ยอดเงินใน wallet, แต้มสะสม, stock สินค้า, quota, counter, สถานะ order/คืนเงิน, การออก key/คูปอง) ต้องมี test 2 แบบนี้เพิ่มเสมอ:

- **Concurrent test** — ยิงหลาย request **พร้อมกันจริง** (`Promise.all`, `xargs -P`, `hey`/`k6`/`ab`) ใส่ resource ตัวเดียวกัน แล้ว assert ผลสุดท้าย เช่น ยอด 100 หัก 30 กับ 20 พร้อมกันต้องเหลือ 50 ไม่ใช่ 70 หรือ 80 และถ้ายอดไม่พอ ต้องสำเร็จได้แค่เท่าที่ยอดรองรับ ห้ามติดลบ
- **Duplicate / replay test** — ส่ง request เดิม (idempotency key / ref id เดียวกัน) ซ้ำทั้งแบบเรียงกันและแบบพร้อมกัน ต้องประมวลผลแค่ครั้งเดียว ครั้งที่ซ้ำต้องได้ผลลัพธ์เดิมกลับไป ไม่ใช่หักซ้ำ
- รันซ้ำหลายรอบ (อย่างน้อย 20–50 รอบ) — race ไม่ได้โผล่ทุกครั้ง ผ่านรอบเดียวไม่ได้แปลว่าไม่มี
- **Lock-loss test** (ถ้ากันด้วย lock) — จำลองว่า lock หาย (ลบ key ระหว่างทาง หรือตั้ง TTL สั้นกว่างาน) แล้วยิงซ้ำ ต้องยังไม่หักหรือจ่ายซ้ำ — พิสูจน์ว่าด่านสุดท้ายใน DB ทำงานจริง ไม่ได้รอดเพราะ lock อย่างเดียว
- รันกับ DB/Redis จริงหรือ instance ทดสอบ ไม่ใช่ mock ใน memory ที่ไม่มี concurrency จริง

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
- **Race condition / ทำซ้ำ** — ทุกจุดที่ อ่าน → คำนวณ → เขียน state ร่วม ต้องตอบได้ว่า "ถ้า 2 request มาพร้อมกัน หรือ request เดิมมาซ้ำ จะเกิดอะไร" และแยกให้ออกว่าเสี่ยงแบบไหน:
  - **Race condition** — หลาย request อ่านหรือแก้ค่าเดียวกันพร้อมกัน จนผลลัพธ์ขึ้นกับจังหวะที่แต่ละ request ทำงาน
  - **Lost update** — ทั้งสองอ่านยอด 100 แล้วหัก 30 กับ 20 แต่ยอดสุดท้ายเหลือ 80 แทน 50 เพราะการเขียนทีหลังทับของก่อน
  - **Duplicate processing** — รายการเดิมถูกส่งซ้ำ (retry, กดซ้ำ, webhook/callback ส่งซ้ำ, consumer รับ message ซ้ำ) แล้วหักเงินซ้ำ → กันด้วย **idempotency**
  - **Double spending** — ยอดเดียวกันถูกใช้จ่ายได้หลายครั้ง เพราะเช็คยอดกับหักยอดไม่ได้อยู่ในก้อนเดียวกัน (TOCTOU)
- **ตรวจว่ากันด้วยกลไกที่ถูกกับระบบที่ใช้อยู่** (เลือกตาม pattern ของ repo อย่าประดิษฐ์ใหม่) — คิดเป็นชั้น ไม่ใช่เลือกอันเดียว:
  - **ด่านสุดท้ายต้องอยู่ที่ DB เสมอ** — ให้ DB เช็คและเขียนในคำสั่งเดียว แล้วเช็คว่าเขียนสำเร็จจริง ต่อให้ด่านอื่นหลุด ก็ยังทำซ้ำไม่ได้:
    - **Atomic แบบมีเงื่อนไข** — SQL `UPDATE ... SET balance = balance - :amt WHERE id = :id AND balance >= :amt` (affected rows = 1), Mongo `findOneAndUpdate({_id, balance: {$gte: amt}}, {$inc: {balance: -amt}})` (ได้ document กลับมา) — `$inc` / `balance = balance - x` เปล่า ๆ กัน lost update ได้ แต่**ไม่กันยอดติดลบหรือ double spending**
    - **State transition แบบมีเงื่อนไข** — `WHERE status = 'pending'` / `{status: "pending"}` จองรายการได้ครั้งเดียว กันจ่าย / ยกเลิก / คืนเงินซ้ำ
    - **Idempotency** — idempotency key / transaction ref ที่มี **unique constraint/index ใน DB** (ไม่ใช่ `find` ก่อนแล้วค่อย `insert`) และเก็บผลครั้งแรกไว้ตอบครั้งที่ซ้ำ
    - **Version check (optimistic)** — `WHERE id = :id AND version = :v` พร้อม `version = version + 1` ถ้า affected rows = 0 ให้ retry หรือ reject
    - ค่าบน Redis ใช้ `INCRBY` / `DECRBY` / Lua script ไม่ใช่ `GET` แล้ว `SET`
  - **Transaction — ใช้เมื่อจำเป็น และรู้ต้นทุน** — หลาย row/collection ต้องสำเร็จพร้อมกัน ใช้ transaction ได้ และต้องรู้ว่า isolation level กันอะไรได้/ไม่ได้ (READ COMMITTED ไม่กัน lost update ให้เอง) แต่ transaction ถือ lock / snapshot ไว้จน commit, write conflict ต้อง retry และตอนโหลดสูงทำให้ทั้งระบบต่อคิว หลายระบบจึงเลือกไม่ใช้ **ถ้า repo ตั้งใจไม่ใช้ transaction ให้ทำตาม ห้ามเพิ่มเองโดยไม่ถาม** แล้วใช้ลำดับขั้นข้างล่างแทน
  - **ลำดับขั้นที่ตามเก็บได้ (แทน rollback)** — งานหลายขั้นต้องเรียงให้ล่มกลางทางแล้วเหลือร่องรอย เช่น เขียนสถานะ `pending` ก่อน → ทำรายการแบบมีเงื่อนไข → เปลี่ยนเป็น `done` ทุกขั้นต้องทำซ้ำได้โดยไม่เกิดผลซ้ำ และมีงาน reconcile ตามเก็บรายการที่ค้าง
  - **Lock — ด่านแรก ไม่ใช่ด่านสุดท้าย** — pessimistic `SELECT ... FOR UPDATE` หรือ distributed lock:
    - ใช้ **`SET key token NX PX ttl` คำสั่งเดียว** ไม่ใช่ `INCR` / `SETNX` แล้วค่อย `EXPIRE` — ถ้าล่มระหว่างสองคำสั่ง key ค้างแบบไม่มี TTL และรายการนั้นทำไม่ได้อีกเลย ปล่อย lock ด้วย token ของตัวเอง (compare-and-delete ใน Lua)
    - หลังได้ lock **อ่านสถานะจาก DB ใหม่เสมอ** ห้ามใช้ข้อมูลที่อ่านไว้ก่อนได้ lock
    - TTL ต้องยาวกว่างานที่ช้าที่สุดตอนโหลดสูง — lock หมดอายุตามเวลา ไม่ใช่ตามงาน และหายได้ตอน Redis restart / failover จึงต้องมีด่านสุดท้ายใน DB เสมอ
    - lock ในหน่วยความจำของ process ใช้ไม่ได้เมื่อมีหลาย instance / pod / worker
- **pattern ที่ดูปลอดภัยแต่ไม่ปลอดภัย** — `if (balance >= amt) save(balance - amt)`, `find` แล้วค่อย `insert` เพื่อกันซ้ำ, `$inc` / `balance - x` ที่ไม่มีเงื่อนไขยอดพอ, `INCR` / `SETNX` แล้ว `EXPIRE` แยกคำสั่ง, กันด้วย lock อย่างเดียวโดยไม่มีเงื่อนไขใน DB, เช็คสถานะจากข้อมูลที่อ่านก่อนได้ lock, lock ในหน่วยความจำของ process เดียว, ตัดสินยอดจาก cache แทนแหล่งจริง
- **Edge case** — null/undefined/empty, ค่าติดลบ, ตัวเลขล้น, timezone, input ที่ยาวผิดปกติ (concurrent write ดูหัวข้อ race condition ด้านบน)
- **Placeholder** — กวาดหา `TODO`, `FIXME`, `XXX`, ค่า mock/hardcode ที่ลืมไว้
- **Regression** — รัน validation จากข้อ 2 อีกรอบหลังแก้เสร็จ และไล่ดู **caller ทั้งหมด** ของทุกอย่างที่เปลี่ยน signature/behavior

**ปิดข้อ 4 ได้เมื่อ:** ตอบได้ว่า input ทุกตัว validate ที่ไหน ใครมีสิทธิ์เรียก state ที่แก้พร้อมกันได้กันด้วยกลไกอะไร (ด่านสุดท้ายใน DB: atomic แบบมีเงื่อนไข / unique / state transition; transaction หรือลำดับขั้นที่ตามเก็บได้; lock ถ้ามี) test พร้อมกัน + ส่งซ้ำผ่าน และ regression ผ่าน

## 5 — PR + self-review + verify

- `git diff` แล้วอ่านเองทีละ hunk **เหมือนเป็น reviewer คนอื่น** — หา debug code ที่ลืมลบ, การแก้ที่หลุดขอบเขต, comment ที่อธิบายของที่ไม่มีแล้ว
- `git status` — เช็คว่าไม่มีไฟล์แปลกปลอมติดมา (scratch script, `.DS_Store`, log, `.env`)
- **verify end-to-end จริง ๆ ไม่ใช่แค่ "โค้ดดูถูก"** — รันคำสั่งจากข้อ 2 แล้วเอา **output จริง** มาแสดง ถ้าพัง บอกว่าพังพร้อม output อย่ากลบ อย่าสรุปว่าผ่านทั้งที่ยังไม่ได้รัน
- ทำตาม release convention ของ repo ถ้ามี (version bump, changelog entry, commit message format)
- **Security review ก่อน deploy (บังคับ)** — ก่อน push ไป branch ที่ trigger deploy, ก่อนเปิด/merge PR หรือก่อนสั่ง deploy ต้องรัน security review บน diff ทั้งหมด: Claude Code ใช้ `/security-review`; Codex ใช้ `/review` แล้วสั่งให้เน้น security; เครื่องมืออื่นที่ไม่มีคำสั่งนี้ ให้ไล่ checklist ข้อ 4 ทั้งหมดบน diff อีกรอบ — finding ทุกข้อต้อง **แก้** หรือ **อธิบายว่าทำไมไม่ใช่ปัญหา** ห้ามปล่อยค้าง ถ้ายังไม่ได้รันหรือยังมี finding ค้าง ห้ามบอกว่าพร้อม deploy
- เตรียม commit message / PR draft ให้ **แต่อย่า commit หรือ push เองถ้าไม่ได้สั่ง** — เช็คด้วยว่าอยู่ branch ไหน และ push ไป branch นั้นจะ trigger deploy อะไรไหม

**ปิดข้อ 5 ได้เมื่อ:** อ่าน diff เองครบแล้ว มี output จริงจากการ verify รัน security review แล้วไม่มี finding ค้าง และ commit/PR พร้อมรอคำสั่ง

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
[x] 5 self-review + verify — <อ่าน diff แล้ว, output จริง, /security-review: ผล + finding ที่แก้, commit พร้อม>
[-] 6 เอกสาร               — ไม่ต้องแก้ เพราะ <เหตุผล>
```

ถ้ามี `[!]` แม้ข้อเดียว **ห้ามรายงานว่างานเสร็จ** — บอกว่าติดอะไรและเหลืออะไร
