# Fleet Inventory System — แผนงาน 12 สัปดาห์

## สถานะความคืบหน้า

| งาน | สถานะ |
|---|---|
| Database schema | ✅ เสร็จแล้ว |
| Docker Compose (PostgreSQL + Redis) | ✅ เสร็จแล้ว |

---

## เดือนที่ 1: โครงสร้างข้อมูล คลังอะไหล่ และสิทธิ์การใช้งาน

### สัปดาห์ที่ 1 — System Design & Setup
- [x] ขึ้นโครงโปรเจกต์ Docker Compose (PostgreSQL + Redis)
- [x] สร้าง Repo บน GitHub
- [x] ออกแบบตารางฐานข้อมูล: `Vehicles`, `Parts`, `Stock_Transactions`, `Work_Orders`, `Users`

### สัปดาห์ที่ 2 — Auth & RBAC
- [ ] ระบบล็อกอิน
- [ ] แบ่งสิทธิ์ผู้ใช้ 3 ระดับ
  - **Admin** — จัดการระบบ
  - **Warehouse** — คุมสต็อกรับเข้า-จ่ายออก
  - **Technician** — ช่างเปิดใบซ่อมและขอเบิกอะไหล่

### สัปดาห์ที่ 3 — Parts Catalog & QR Code
- [ ] ระบบเพิ่มข้อมูลอะไหล่ (รหัส Part Number, จำนวนขั้นต่ำที่ต้องสั่งซื้อ)
- [ ] เขียน Python สร้าง QR Code ประจำตัวอะไหล่แต่ละชิ้น

### สัปดาห์ที่ 4 — Inventory Movement
- [ ] ระบบรับอะไหล่เข้าคลัง (Stock In)
- [ ] ระบบเบิกออก (Stock Out)
- [ ] บันทึกประวัติ (Audit Log) ทุกครั้งที่มีการขยับตัวเลขสต็อก

---

## เดือนที่ 2: ระบบใบสั่งซ่อม (Work Order) และการทำงานอัตโนมัติ

### สัปดาห์ที่ 5 — Vehicle & Fleet Management
- [ ] ระบบลงทะเบียนรถ: เลขตัวถัง (VIN), รุ่นรถดัดแปลง (เช่น Ambulance / Armored Vehicle), เลขไมล์ล่าสุด
- [ ] ประวัติการซ่อมของรถแต่ละคัน

### สัปดาห์ที่ 6 — Work Order & Stock Locking
- [ ] หน้าเปิดใบสั่งซ่อม
- [ ] เมื่อช่างกดเบิกอะไหล่เข้าใบซ่อม ระบบตัดสต็อกทันที
- [ ] ใช้ Database Transaction ป้องกันสต็อกติดลบ

### สัปดาห์ที่ 7 — Low-Stock Alert & Background Jobs
- [ ] ตั้งค่า Celery + Redis
- [ ] ตั้งเวลาเช็กสต็อกอัตโนมัติทุกวัน
- [ ] ส่งอีเมลแจ้งเตือนฝ่ายจัดซื้อเมื่ออะไหล่ต่ำกว่าจุดสั่งซื้อ (Reorder Point)

### สัปดาห์ที่ 8 — Excel/CSV Integration
- [ ] อัปโหลดไฟล์ Excel เพื่อนำเข้าสต็อกทีละหลายรายการ (pandas / openpyxl)
- [ ] Export รายงานการเบิกอะไหล่ประจำเดือน

---

## เดือนที่ 3: Dashboard วิเคราะห์ข้อมูล การทดสอบ และขึ้นระบบจริง

### สัปดาห์ที่ 9 — Manager Dashboard
- [ ] หน้าสรุปผลด้วยกราฟ
  - รถรุ่นไหนซ่อมบ่อยสุด
  - มูลค่าอะไหล่คงคลัง
  - ต้นทุนค่าซ่อมต่อคัน

### สัปดาห์ที่ 10 — Automated Testing
- [ ] เขียน Test ด้วย pytest ครอบคลุมจุดสำคัญ
  - เคสเบิกอะไหล่เกินจำนวนที่มี
  - เคสคำนวณต้นทุนใบซ่อม

### สัปดาห์ที่ 11 — CI/CD & Code Quality
- [ ] ตั้งค่า GitHub Actions รัน pytest อัตโนมัติทุกครั้งที่ Push
- [ ] รัน Linter (ruff) อัตโนมัติทุกครั้งที่ Push

### สัปดาห์ที่ 12 — Deploy & English Portfolio
- [ ] นำระบบขึ้น Cloud จริง (Backend: Render/Railway, Frontend: Vercel)
- [ ] เขียน README.md ภาษาอังกฤษแบบมืออาชีพ
- [ ] Diagram อธิบายสถาปัตยกรรมระบบ
