# Race condition / ทำซ้ำ — รายละเอียดของข้อ 2 และ 4

อ่านไฟล์นี้เมื่อข้อ 1 พบว่างานแตะ state ที่หลาย request แก้พร้อมกันได้ (ยอดเงินใน wallet, แต้มสะสม, stock สินค้า, quota, counter, สถานะ order/คืนเงิน, การออก key/คูปอง) หรือจุดที่ request อาจถูกส่งซ้ำ (retry, กดซ้ำ, webhook/callback, queue)

## ความเสี่ยง 4 แบบ

- **Race condition** — หลาย request อ่านหรือแก้ค่าเดียวกันพร้อมกัน จนผลลัพธ์ขึ้นกับจังหวะที่แต่ละ request ทำงาน
- **Lost update** — ทั้งสองอ่านยอด 100 แล้วหัก 30 กับ 20 แต่ยอดสุดท้ายเหลือ 80 แทน 50 เพราะการเขียนทีหลังทับของก่อน
- **Duplicate processing** — รายการเดิมถูกส่งซ้ำ (retry, กดซ้ำ, webhook/callback ส่งซ้ำ, consumer รับ message ซ้ำ) แล้วหักเงินซ้ำ → กันด้วย **idempotency**
- **Double spending** — ยอดเดียวกันถูกใช้จ่ายได้หลายครั้ง เพราะเช็คยอดกับหักยอดไม่ได้อยู่ในก้อนเดียวกัน (TOCTOU)

## Test ที่ต้องมี (ข้อ 2)

- **Concurrent test** — ยิงหลาย request **พร้อมกันจริง** (`Promise.all`, `xargs -P`, `hey`/`k6`/`ab`) ใส่ resource ตัวเดียวกัน แล้ว assert ผลสุดท้าย เช่น ยอด 100 หัก 30 กับ 20 พร้อมกันต้องเหลือ 50 ไม่ใช่ 70 หรือ 80 และถ้ายอดไม่พอ ต้องสำเร็จได้แค่เท่าที่ยอดรองรับ ห้ามติดลบ
- **Duplicate / replay test** — ส่ง request เดิม (idempotency key / ref id เดียวกัน) ซ้ำทั้งแบบเรียงกันและแบบพร้อมกัน ต้องประมวลผลแค่ครั้งเดียว ครั้งที่ซ้ำต้องได้ผลลัพธ์เดิมกลับไป ไม่ใช่หักซ้ำ
- รันซ้ำหลายรอบ (อย่างน้อย 20–50 รอบ) — race ไม่ได้โผล่ทุกครั้ง ผ่านรอบเดียวไม่ได้แปลว่าไม่มี
- **Lock-loss test** (ถ้ากันด้วย lock) — จำลองว่า lock หาย (ลบ key ระหว่างทาง หรือตั้ง TTL สั้นกว่างาน) แล้วยิงซ้ำ ต้องยังไม่หักหรือจ่ายซ้ำ — พิสูจน์ว่าด่านสุดท้ายใน DB ทำงานจริง ไม่ได้รอดเพราะ lock อย่างเดียว
- รันกับ DB/Redis จริงหรือ instance ทดสอบ ไม่ใช่ mock ใน memory ที่ไม่มี concurrency จริง

## กลไกป้องกัน (ข้อ 4) — คิดเป็นชั้น ไม่ใช่เลือกอันเดียว

เลือกตาม pattern ของ repo อย่าประดิษฐ์ใหม่

### 1. ด่านสุดท้ายใน DB — ต้องมีเสมอ

- **Atomic แบบมีเงื่อนไข** — SQL `UPDATE ... SET balance = balance - :amt WHERE id = :id AND balance >= :amt` (affected rows = 1), Mongo `findOneAndUpdate({_id, balance: {$gte: amt}}, {$inc: {balance: -amt}})` (ได้ document กลับมา) — `$inc` / `balance = balance - x` เปล่า ๆ กัน lost update ได้ แต่**ไม่กันยอดติดลบหรือ double spending**
- **State transition แบบมีเงื่อนไข** — `WHERE status = 'pending'` / `{status: "pending"}` จองรายการได้ครั้งเดียว กันจ่าย / ยกเลิก / คืนเงินซ้ำ
- **Idempotency** — idempotency key / transaction ref ที่มี **unique constraint/index ใน DB** (ไม่ใช่ `find` ก่อนแล้วค่อย `insert`) และเก็บผลครั้งแรกไว้ตอบครั้งที่ซ้ำ
- **Version check (optimistic)** — `WHERE id = :id AND version = :v` พร้อม `version = version + 1` ถ้า affected rows = 0 ให้ retry หรือ reject
- ค่าบน Redis ใช้ `INCRBY` / `DECRBY` / Lua script ไม่ใช่ `GET` แล้ว `SET`

ถ้าไม่มีด่านนี้ ต่อให้มี lock หรือ transaction ก็ยังพลาดได้

### 2. งานหลายขั้น — ต้องตามเก็บได้ (transaction ไม่บังคับ)

งานที่ต้องเขียนหลาย row / collection (เช่น ยอดเงิน + log + สถานะ order) ต้องไม่ค้างครึ่งทางแบบไม่มีร่องรอย ทำได้ 2 ทาง เลือกตามที่ repo ใช้อยู่:

- **ลำดับขั้นที่ตามเก็บได้ (ไม่ต้องใช้ transaction)** — หลักคือ ถ้าล่มกลางทาง ต้องเหลือร่องรอยว่าค้างขั้นไหน, ทุกขั้นทำซ้ำได้โดยไม่เกิดผลซ้ำ และมีงาน reconcile ตามเก็บรายการที่ค้าง **ไม่ได้บังคับชื่อหรือลำดับสถานะ** ใช้ status / field / log ที่ระบบมีอยู่ ตัวอย่างหนึ่งคือ บันทึกรายการไว้ก่อนลงมือ → ทำรายการแบบมีเงื่อนไข → อัปเดตว่าเสร็จ
- **Transaction** — ใช้ได้ถ้า repo ใช้อยู่แล้วและคุ้มต้นทุน ต้องรู้ว่า isolation level กันอะไรได้/ไม่ได้ (READ COMMITTED ไม่กัน lost update ให้เอง) ต้นทุนคือถือ lock / snapshot ไว้จน commit, write conflict ต้อง retry และตอนโหลดสูงทำให้ทั้งระบบต่อคิว
- **ถ้า repo ตั้งใจไม่ใช้ transaction ห้ามเพิ่มเองโดยไม่ถาม** และ transaction ไม่ได้แทนด่านสุดท้ายในข้อ 1

### 3. Lock — ด่านแรก ไม่ใช่ด่านสุดท้าย (ใช้หรือไม่ก็ได้)

- ใช้ **`SET key token NX PX ttl` คำสั่งเดียว** ไม่ใช่ `INCR` / `SETNX` แล้วค่อย `EXPIRE` — ถ้าล่มระหว่างสองคำสั่ง key ค้างแบบไม่มี TTL และรายการนั้นทำไม่ได้อีกเลย ปล่อย lock ด้วย token ของตัวเอง (compare-and-delete ใน Lua)
- หลังได้ lock **อ่านสถานะจาก DB ใหม่เสมอ** ห้ามใช้ข้อมูลที่อ่านไว้ก่อนได้ lock
- TTL ต้องยาวกว่างานที่ช้าที่สุดตอนโหลดสูง — lock หมดอายุตามเวลา ไม่ใช่ตามงาน และหายได้ตอน Redis restart / failover จึงต้องมีด่านสุดท้ายใน DB เสมอ
- lock ในหน่วยความจำของ process ใช้ไม่ได้เมื่อมีหลาย instance / pod / worker

## Pattern ที่ดูปลอดภัยแต่ไม่ปลอดภัย

- `if (balance >= amt) save(balance - amt)`
- `find` แล้วค่อย `insert` เพื่อกันซ้ำ
- `$inc` / `balance - x` ที่ไม่มีเงื่อนไขยอดพอ
- `INCR` / `SETNX` แล้ว `EXPIRE` แยกคำสั่ง
- กันด้วย lock อย่างเดียวโดยไม่มีเงื่อนไขใน DB
- เช็คสถานะจากข้อมูลที่อ่านก่อนได้ lock
- lock ในหน่วยความจำของ process เดียว
- ตัดสินยอดจาก cache แทนแหล่งจริง
