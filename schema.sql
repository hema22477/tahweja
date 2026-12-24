-- ==========================================================
-- Tahweega Operations Database Schema (Supabase / PostgreSQL)
-- الصق هذا الكود بالكامل في Supabase -> SQL Editor -> Run
-- يشمل كل محافظات مصر (27 محافظة) + المراكز الرئيسية + قوالب واتساب
-- ملاحظة: أسعار الشحن المبدئية هي متوسطات تقريبية قابلة للتعديل فوراً من الموقع
-- ==========================================================

create extension if not exists "pgcrypto";

-- 1) Products
create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  sku text unique not null,
  name text not null,
  category text default '',
  variant text default '250 جم',
  price numeric(10,2) not null default 0,
  stock integer not null default 0,
  description text default '',
  shopify_variant_id text,
  created_at timestamptz not null default now()
);

-- 2) Governorates & Centers
create table if not exists public.governorates (
  id uuid primary key default gen_random_uuid(),
  name text unique not null,
  created_at timestamptz not null default now()
);

create table if not exists public.centers (
  id uuid primary key default gen_random_uuid(),
  governorate_id uuid not null references public.governorates(id) on delete cascade,
  name text not null,
  price numeric(10,2) not null default 0,
  created_at timestamptz not null default now(),
  unique(governorate_id, name)
);

-- 3) Orders
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_code text unique not null,
  shopify_order_id text unique,
  shopify_order_name text,
  source text not null default 'page' check (source in ('shopify', 'page')),
  status text not null default 'new' check (status in ('new', 'confirmed', 'preparing', 'shipped', 'delivered', 'cancelled')),
  customer_name text not null,
  phone text not null,
  governorate_id uuid references public.governorates(id) on delete set null,
  center_id uuid references public.centers(id) on delete set null,
  governorate_name text default '',
  center_name text default '',
  address text not null default '',
  shipping_company text default '',
  waybill text default '',
  shipping_cost numeric(10,2) not null default 0,
  notes text default '',
  updated_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 4) Order Items
create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  qty integer not null default 1 check (qty > 0),
  unit_price numeric(10,2) not null default 0
);

-- 5) WhatsApp Templates
create table if not exists public.whatsapp_templates (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  body text not null,
  created_at timestamptz not null default now()
);

-- 6) Sync Logs
create table if not exists public.sync_logs (
  id uuid primary key default gen_random_uuid(),
  type text not null check (type in ('webhook', 'api', 'manual', 'error')),
  message text not null,
  order_id uuid references public.orders(id) on delete set null,
  created_at timestamptz not null default now()
);

-- Auto-update updated_at trigger
create or replace function public.handle_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_orders_updated_at on public.orders;
create trigger trg_orders_updated_at
  before update on public.orders
  for each row execute function public.handle_updated_at();

-- ==========================================================
-- Row Level Security (RLS) — حماية البيانات للمستخدمين المسجلين فقط
-- ==========================================================
alter table public.products enable row level security;
alter table public.governorates enable row level security;
alter table public.centers enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.whatsapp_templates enable row level security;
alter table public.sync_logs enable row level security;

drop policy if exists "Authenticated full access products" on public.products;
drop policy if exists "Authenticated full access governorates" on public.governorates;
drop policy if exists "Authenticated full access centers" on public.centers;
drop policy if exists "Authenticated full access orders" on public.orders;
drop policy if exists "Authenticated full access order_items" on public.order_items;
drop policy if exists "Authenticated full access templates" on public.whatsapp_templates;
drop policy if exists "Authenticated full access sync_logs" on public.sync_logs;

create policy "Authenticated full access products" on public.products for all to authenticated using (true) with check (true);
create policy "Authenticated full access governorates" on public.governorates for all to authenticated using (true) with check (true);
create policy "Authenticated full access centers" on public.centers for all to authenticated using (true) with check (true);
create policy "Authenticated full access orders" on public.orders for all to authenticated using (true) with check (true);
create policy "Authenticated full access order_items" on public.order_items for all to authenticated using (true) with check (true);
create policy "Authenticated full access templates" on public.whatsapp_templates for all to authenticated using (true) with check (true);
create policy "Authenticated full access sync_logs" on public.sync_logs for all to authenticated using (true) with check (true);

-- Enable Realtime on orders so updates appear immediately for all staff
do $$
begin
  alter publication supabase_realtime add table public.orders;
exception when duplicate_object then
  null;
end $$;

-- ==========================================================
-- Real Tahweega Products from Excel (37 صنف — سعر وتكلفة 250 جرام)
-- ==========================================================
insert into public.products (sku, name, category, variant, price, stock, description) values
  ('THW-TRK-01', 'كلاسيك فاتح سادة', 'البن التركي', '250 جم', 195, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا-تحميص فاتح -طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام تقيل ومكسرات شوية -يناسب الذوق العام'),
  ('THW-TRK-02', 'كلاسيك فاتح محوج', 'البن التركي', '250 جم', 220, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا-تحميص فاتح-طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام تقيل مع تحويجة مميزة ومكسرات شوية -يناسب الذوق العام'),
  ('THW-TRK-03', 'كلاسيك وسط سادة', 'البن التركي', '250 جم', 195, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا-تحميص وسط -طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام تقيل ومكسرات شوية -يناسب الذوق العام'),
  ('THW-TRK-04', 'كلاسيك وسط محوج', 'البن التركي', '250 جم', 220, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا-تحميص وسط-طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام تقيل مع تحويجة مميزة ومكسرات شوية -يناسب الذوق العام'),
  ('THW-TRK-05', 'كلاسيك غامق سادة', 'البن التركي', '250 جم', 210, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا-تحميص غامق -طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام تقيل ومكسرات شوية -يناسب الذوق العام'),
  ('THW-TRK-06', 'كلاسيك غامق محوج', 'البن التركي', '250 جم', 225, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا-تحميص غامق-طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام تقيل مع تحويجة مميزة ومكسرات شوية -يناسب الذوق العام'),
  ('THW-TRK-07', 'بلاتينم فاتح سادة', 'البن التركي', '250 جم', 240, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا مع زيادة نسبة الارابيكا-تحميص فاتح -طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام متوسط وبتدي طعم ميكس شوكليت ومكسرات -يناسب gen z اكتر شيء طعمها مناسب حتي لو مش من عشاق القهوة'),
  ('THW-TRK-08', 'بلاتينم فاتح محوج', 'البن التركي', '250 جم', 260, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا مع زيادة نسبة الارابيكا-تحميص فاتح-طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام متوسط  مع تحويجة مميزة وبتدي طعم ميكس شوكليت ومكسرات -يناسب gen z اكتر شيء طعمها مناسب حتي لو مش من عشاق القهوة'),
  ('THW-TRK-09', 'بلاتينم وسط سادة', 'البن التركي', '250 جم', 240, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا مع زيادة نسبة الارابيكا-تحميص وسط -طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام متوسط وبتدي طعم ميكس شوكليت ومكسرات -يناسب gen z اكتر شيء طعمها مناسب حتي لو مش من عشاق القهوة'),
  ('THW-TRK-10', 'بلاتينم وسط محوج', 'البن التركي', '250 جم', 260, 50, 'قهوة تركي سادة -ميكس مابين الروبيستا والارابيكا مع زيادة نسبة الارابيكا-تحميص وسط-طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام متوسط  مع تحويجة مميزة وبتدي طعم ميكس شوكليت ومكسرات -يناسب gen z اكتر شيء طعمها مناسب حتي لو مش من عشاق القهوة'),
  ('THW-TRK-11', 'بريميم وسط سادة', 'البن التركي', '250 جم', 280, 50, 'قهوة تركي سادة -حبوب ارابيكا 100%-تحميص وسط -طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام متوسط وبتدي طعم دارك شوكليت  -يناسب الكيفة اللي بيحبو التيست القوي التقيل زي محبين الاسبريسو'),
  ('THW-TRK-12', 'بريميم وسط محوج', 'البن التركي', '250 جم', 300, 50, 'قهوة تركي سادة -حبوب ارابيكا 100%-تحميص وسط-تحميص وسط-طحن تركي ناعم-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام متوسط وبتدي طعم دارك شوكليت  -يناسب الكيفة اللي بيحبو التيست القوي التقيل زي محبين الاسبريسو'),
  ('THW-FLV-01', 'فرنساوي سادة', 'بن النكهات', '250 جم', 180, 50, 'مكوناتها بن حبشي ف بالتالي هي 100 % ارابيكا مع كريمر ولبن وفليفرز-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي-بتناسب عشاق القهوة الفليفر وبتناسب الجميع'),
  ('THW-FLV-02', 'فرنساوي بندق', 'بن النكهات', '250 جم', 220, 50, 'مكوناتها بن حبشي ف بالتالي هي 100 % ارابيكا مع كريمر ولبن وفليفرز ونكهة البندق-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي-بتناسب عشاق القهوة الفليفر وبتناسب الجميع'),
  ('THW-FLV-03', 'فرنساوي كراميل', 'بن النكهات', '250 جم', 200, 50, 'مكوناتها بن حبشي ف بالتالي هي 100 % ارابيكا مع كريمر ولبن وفليفرز ونكهة الكراميل-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي-بتناسب عشاق القهوة الفليفر وبتناسب الجميع'),
  ('THW-FLV-04', 'فرنساوي سولتيد كراميل', 'بن النكهات', '250 جم', 200, 50, 'مكوناتها بن حبشي ف بالتالي هي 100 % ارابيكا مع كريمر ولبن وفليفرز ونكهة سولتيد كراميل-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي-بتناسب عشاق القهوة الفليفر وبتناسب الجميع'),
  ('THW-FLV-05', 'فرنساوي فانيليا', 'بن النكهات', '250 جم', 200, 50, 'مكوناتها بن حبشي ف بالتالي هي 100 % ارابيكا مع كريمر ولبن وفليفرز ونكهة الفانيليا-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي-بتناسب عشاق القهوة الفليفر وبتناسب الجميع'),
  ('THW-ESP-01', 'اسبريسو سجنتشر', 'الاسبريسو', '250 جم', 320, 50, 'اسبريسو-100% ارابيكا-بتطحن علي حسب ماكينة او حسب رغبة العميل-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - بتناسب عشاق الاسبريسو لو عايز شوت اسبريسو يظبط دماغك'),
  ('THW-ESP-02', 'اسبريسو تيربو', 'الاسبريسو', '250 جم', 280, 50, 'اسبريسو-70% 30%-بتطحن علي حسب ماكينة او حسب رغبة العميل-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - بتناسب عشاق الاسبريسو لو عايز شوت اسبريسو يظبط دماغك او مع اللبن'),
  ('THW-ESP-03', 'اسبريسو راش', 'الاسبريسو', '250 جم', 250, 50, 'اسبريسو-60% 40%-بتطحن علي حسب ماكينة او حسب رغبة العميل-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - بتناسب عشاق الاسبريسو لو عايز شوت اسبريسو يظبط دماغك او مع اللبن'),
  ('THW-SGL-01', 'برازيلي', 'single origin', '250 جم', 230, 50, 'قهوة من البرازيل 100 % ارابيكا-محمص تحميص وسط يناسب القهوة التركي -الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي - قوام متوازن ونكهات من مكسرات وكاكاو -يناسب الذوق العام'),
  ('THW-SGL-02', 'كولومبي', 'single origin', '250 جم', 320, 50, 'قهوة من كولومبيا 100 % ارابيكا-محمص تحميص وسط يناسب القهوة التركي -الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي -الذي يجمع بين المذاق الناعم والقوام المتوازن والرائحة الغنية.يتميز بطابع متناسق مع لمسات من الكراميل والفواكه والمكسرات، وحموضة متوسطة تضيف انتعاشًا لطيفًا للمذاق.-يناسب الذوق العام'),
  ('THW-SGL-03', 'حبشي', 'single origin', '250 جم', 230, 50, 'قهوة من اثيوبيا 100 % ارابيكا-محمص تحميص وسط يناسب القهوة التركي -الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي -يتميز بطابع عطري مميز ومذاق غني، مع لمسات فاكهية وزهرية وحموضة لطيفة -يناسب الذوق العام'),
  ('THW-SGL-04', 'يمني', 'single origin', '250 جم', 590, 50, 'من أرض القهوة العريقة اليمن  100 % ارابيكا-محمص تحميص وسط يناسب القهوة التركي -الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي -ليقدم لك تجربة استثنائية تجمع بين الأصالة وعمق النكهة-يتميز بشخصية غنية ومذاق معقد، مع لمسات من الفواكه المجففة والتوابل ونفحات عطرية مميزة -يناسب الذوق العام'),
  ('THW-WNT-01', 'سحلب', 'مشروبات شتوية', '250 جم', 60, 50, 'سحلب'),
  ('THW-WNT-02', 'بودر شوكليت', 'مشروبات شتوية', '250 جم', 240, 50, 'بودر شوكليت بلجيكي-الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي'),
  ('THW-SPC-01', 'قهوة تيتان(جينسينج)', 'قهوة مميزة', '250 جم', 280, 50, 'قهوة بريميم مع تحويجتنا المميزة -الوزن المتاح يبدا من 125 جرام صافي والكمية متاحة بقي لاكبر قدر عادي-بتدي باور ف بالتالي بتناسب الرياضيين والمتزوجين'),
  ('THW-SPC-02', 'قهوة عربي', 'قهوة مميزة', '250 جم', 230, 50, ''),
  ('THW-SPC-03', 'قهوة تخسيس', 'قهوة مميزة', '250 جم', 185, 50, ''),
  ('THW-INS-01', 'نسكافيه كلاسيك', 'قهوة سريعة التحضير', '250 جم', 285, 50, 'النسكافيه الكلاسيك بديل للقهوة ويستخدم في مشروبات الايس كوفي بديلا للاسبريسو بيناسب اللي بيحب يشرب حاجه قريبة من القهوة والاسبريسو بس بنفس التيست والتركيز'),
  ('THW-INS-02', 'نسكافيه جولد', 'قهوة سريعة التحضير', '250 جم', 460, 50, 'نفس وصف الكلاسيك بس ده جودة بريميم'),
  ('THW-NUT-01', 'كاجو', 'مكسرات', '250 جم', 230, 50, ''),
  ('THW-NUT-02', 'لوز', 'مكسرات', '250 جم', 195, 50, ''),
  ('THW-NUT-03', 'بندق', 'مكسرات', '250 جم', 255, 50, ''),
  ('THW-NUT-04', 'فستق', 'مكسرات', '250 جم', 295, 50, ''),
  ('THW-NUT-05', 'عين جمل', 'مكسرات', '250 جم', 180, 50, ''),
  ('THW-NUT-06', 'ميكس مكسرات', 'مكسرات', '250 جم', 230, 50, '')
on conflict (sku) do update set name = excluded.name, category = excluded.category, price = excluded.price, description = excluded.description;

-- ==========================================================
-- All 27 Egyptian Governorates (جميع محافظات مصر)
-- ==========================================================
insert into public.governorates (name) values
  ('القاهرة'), ('الجيزة'), ('القليوبية'), ('الإسكندرية'),
  ('البحيرة'), ('مطروح'), ('الدقهلية'), ('الغربية'),
  ('الشرقية'), ('المنوفية'), ('كفر الشيخ'), ('دمياط'),
  ('بورسعيد'), ('الإسماعيلية'), ('السويس'),
  ('الفيوم'), ('بني سويف'), ('المنيا'), ('أسيوط'),
  ('سوهاج'), ('قنا'), ('الأقصر'), ('أسوان'),
  ('البحر الأحمر'), ('الوادي الجديد'), ('شمال سيناء'), ('جنوب سيناء')
on conflict (name) do nothing;

-- Major Centers & Estimated Average Shipping Prices (EGP)
insert into public.centers (governorate_id, name, price)
select g.id, v.center_name, v.price
from (values
  -- القاهرة
  ('القاهرة', 'مدينة نصر', 55),
  ('القاهرة', 'مصر الجديدة', 55),
  ('القاهرة', 'المعادي', 55),
  ('القاهرة', 'التجمع الخامس / القاهرة الجديدة', 60),
  ('القاهرة', 'شبرا', 55),
  ('القاهرة', 'وسط البلد', 55),
  ('القاهرة', 'حلوان', 60),
  ('القاهرة', 'المرج / عين شمس / المطرية', 55),
  ('القاهرة', 'الشروق / مدينتي / بدر', 65),
  ('القاهرة', 'العبور', 60),
  -- الجيزة
  ('الجيزة', 'الدقي والمهندسين', 55),
  ('الجيزة', 'فيصل والهرم', 55),
  ('الجيزة', 'العمرانية / الطالبية', 55),
  ('الجيزة', 'إمبابة / الوراق', 55),
  ('الجيزة', 'الشيخ زايد', 65),
  ('الجيزة', '6 أكتوبر / حدائق أكتوبر', 65),
  ('الجيزة', 'البدرشين / الحوامدية / العياط', 70),
  -- القليوبية
  ('القليوبية', 'بنها', 65),
  ('القليوبية', 'شبرا الخيمة', 55),
  ('القليوبية', 'القناطر الخيرية / شلقان', 60),
  ('القليوبية', 'قليوب', 60),
  ('القليوبية', 'طوخ / قها', 65),
  ('القليوبية', 'شبين القناطر / الخانكة', 65),
  ('القليوبية', 'كفر شكر', 70),
  -- الإسكندرية
  ('الإسكندرية', 'سموحة', 65),
  ('الإسكندرية', 'سيدي جابر / محرم بك', 65),
  ('الإسكندرية', 'ميامي / سيدي بشر / المنتزه', 70),
  ('الإسكندرية', 'العجمي', 75),
  ('الإسكندرية', 'برج العرب / العامرية', 80),
  -- البحيرة
  ('البحيرة', 'دمنهور', 75),
  ('البحيرة', 'كفر الدوار', 75),
  ('البحيرة', 'إيتاي البارود / أبو حمص', 80),
  ('البحيرة', 'كوم حمادة / بدر', 80),
  -- مطروح
  ('مطروح', 'مرسى مطروح', 95),
  ('مطروح', 'العلمين / الحمام / الضبعة', 90),
  -- الدقهلية
  ('الدقهلية', 'المنصورة', 70),
  ('الدقهلية', 'طلخا', 70),
  ('الدقهلية', 'ميت غمر / أجا', 75),
  ('الدقهلية', 'السنبلاوين / دكرنس', 75),
  ('الدقهلية', 'بلقاس / شربين / المنزلة', 80),
  -- الغربية
  ('الغربية', 'طنطا', 70),
  ('الغربية', 'المحلة الكبرى', 70),
  ('الغربية', 'زفتى / كفر الزيات', 75),
  ('الغربية', 'السنطة / قطور / بسيون / سمنود', 75),
  -- الشرقية
  ('الشرقية', 'الزقازيق', 70),
  ('الشرقية', 'العاشر من رمضان', 65),
  ('الشرقية', 'بلبيس / منيا القمح', 70),
  ('الشرقية', 'فاقوس / أبو كبير / ههيا', 75),
  ('الشرقية', 'الحسينية / ديرب نجم', 80),
  -- المنوفية
  ('المنوفية', 'شبين الكوم', 70),
  ('المنوفية', 'السادات', 75),
  ('المنوفية', 'منوف / أشمون / الباجور', 75),
  ('المنوفية', 'قويسنا / بركة السبع / تلا', 70),
  -- كفر الشيخ
  ('كفر الشيخ', 'كفر الشيخ', 75),
  ('كفر الشيخ', 'دسوق', 75),
  ('كفر الشيخ', 'بلطيم / سيدي سالم / الحامول', 80),
  -- دمياط
  ('دمياط', 'دمياط', 75),
  ('دمياط', 'دمياط الجديدة / رأس البر', 75),
  ('دمياط', 'فارسكور / الزرقا / كفر سعد', 80),
  -- مدن القناة
  ('بورسعيد', 'بورسعيد / بورفؤاد', 75),
  ('الإسماعيلية', 'الإسماعيلية', 75),
  ('الإسماعيلية', 'فايد / القنطرة / التل الكبير', 80),
  ('السويس', 'السويس', 75),
  ('السويس', 'العين السخنة', 85),
  -- الصعيد
  ('الفيوم', 'بندر الفيوم', 80),
  ('الفيوم', 'سنورس / طامية / إطسا / أبشواي', 85),
  ('بني سويف', 'بني سويف', 80),
  ('بني سويف', 'الواسطى / ناصر / ببا / الفشن', 85),
  ('المنيا', 'المنيا / المنيا الجديدة', 85),
  ('المنيا', 'ملوي / سمالوط / بني مزار / مغاغة', 90),
  ('أسيوط', 'أسيوط', 90),
  ('أسيوط', 'أسيوط الجديدة / ديروط / منفلوط / أبو تيج', 95),
  ('سوهاج', 'سوهاج', 90),
  ('سوهاج', 'جرجا / طهطا / أخميم / البلينا', 95),
  ('قنا', 'قنا', 95),
  ('قنا', 'نجع حمادي / دشنا / قوص', 100),
  ('الأقصر', 'الأقصر', 95),
  ('الأقصر', 'إسنا / أرمنت', 100),
  ('أسوان', 'أسوان', 100),
  ('أسوان', 'كوم أمبو / إدفو / دراو', 105),
  -- محافظات حدودية
  ('البحر الأحمر', 'الغردقة', 95),
  ('البحر الأحمر', 'سفاجا / القصير / مرسى علم', 105),
  ('الوادي الجديد', 'الخارجة / الداخلة', 110),
  ('شمال سيناء', 'العريش / بئر العبد', 105),
  ('جنوب سيناء', 'شرم الشيخ', 100),
  ('جنوب سيناء', 'دهب / الطور / نويبع', 105)
) as v(gov_name, center_name, price)
join public.governorates g on g.name = v.gov_name
on conflict (governorate_id, name) do nothing;

-- ==========================================================
-- WhatsApp Templates
-- ==========================================================
insert into public.whatsapp_templates (name, body)
select v.name, v.body
from (values
  ('تأكيد الأوردر', E'أهلاً أ/ {name}، شكراً لطلبك من تَحْوِيجَة ☕\n\nتفاصيل طلبك رقم ({order_id}):\n{items}\n\nسعر المنتجات: {subtotal} ج.م\nالشحن ({governorate} - {center}): {shipping} ج.م\nالإجمالي: {total} ج.م\n\nالعنوان: {address}\n\nلو البيانات تمام، رد علينا بكلمة "تأكيد" عشان نبدأ التجهيز فوراً 💛'),
  ('تم الشحن + رقم البوليصة', E'أهلاً أ/ {name}، أوردرك من تَحْوِيجَة ({order_id}) اتسلم لشركة الشحن ({shipping_company}) 🚚\n\nرقم البوليصة للمتابعة: {waybill}\nالإجمالي عند الاستلام: {total} ج.م\n\nبنتمناك تجربة قهوة ممتازة!'),
  ('تأكيد تعديل الأوردر', E'أهلاً أ/ {name}، تم تعديل طلبك رقم ({order_id}) حسب طلبك:\n{items}\n\nالإجمالي الجديد شامل الشحن: {total} ج.م\n\nهل هناك أي تعديل آخر قبل التجهيز؟'),
  ('متابعة بعد التسليم', E'مساء الخير أ/ {name} ☕\nنتمنى تكون طلبية تَحْوِيجَة ({order_id}) عجبتك ووصلتك بأفضل حالة.\nلو حابب تشاركنا رأيك أو تطلب أي توليفة تانية، إحنا دايماً في خدمتك!')
) as v(name, body)
where not exists (select 1 from public.whatsapp_templates t where t.name = v.name);

-- ==========================================================
-- Admin-Only Roles & Private Product Costs (التكلفة تظهر للأدمن فقط)
-- ==========================================================
create table if not exists public.user_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'staff' check (role in ('admin', 'staff')),
  created_at timestamptz not null default now()
);

alter table public.user_roles enable row level security;

drop policy if exists "Users can read own role" on public.user_roles;
create policy "Users can read own role" on public.user_roles
  for select to authenticated using (auth.uid() = user_id);

create or replace function public.is_admin()
returns boolean language sql security definer stable as $$
  select exists (
    select 1 from public.user_roles
    where user_id = auth.uid() and role = 'admin'
  );
$$;

create table if not exists public.product_costs (
  product_id uuid primary key references public.products(id) on delete cascade,
  cost numeric(10,2),
  updated_at timestamptz not null default now()
);

alter table public.product_costs enable row level security;

drop policy if exists "Admin only product costs" on public.product_costs;
create policy "Admin only product costs" on public.product_costs
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Seed private product costs (37 صنف)
insert into public.product_costs (product_id, cost)
select p.id, v.cost
from (values
  ('THW-TRK-01', 105::numeric),
  ('THW-TRK-02', 119::numeric),
  ('THW-TRK-03', 105::numeric),
  ('THW-TRK-04', 119::numeric),
  ('THW-TRK-05', 111::numeric),
  ('THW-TRK-06', 124::numeric),
  ('THW-TRK-07', 113::numeric),
  ('THW-TRK-08', 126::numeric),
  ('THW-TRK-09', 113::numeric),
  ('THW-TRK-10', 126::numeric),
  ('THW-TRK-11', 140::numeric),
  ('THW-TRK-12', 153::numeric),
  ('THW-FLV-01', 96::numeric),
  ('THW-FLV-02', 120::numeric),
  ('THW-FLV-03', 106::numeric),
  ('THW-FLV-04', 106::numeric),
  ('THW-FLV-05', 106::numeric),
  ('THW-ESP-01', 174::numeric),
  ('THW-ESP-02', 154::numeric),
  ('THW-ESP-03', 132::numeric),
  ('THW-SGL-01', 129::numeric),
  ('THW-SGL-02', 191::numeric),
  ('THW-SGL-03', 129::numeric),
  ('THW-SGL-04', 348::numeric),
  ('THW-WNT-01', 30::numeric),
  ('THW-WNT-02', 136::numeric),
  ('THW-SPC-01', 160::numeric),
  ('THW-SPC-02', 130::numeric),
  ('THW-SPC-03', 101::numeric),
  ('THW-INS-01', 171::numeric),
  ('THW-INS-02', 276::numeric),
  ('THW-NUT-01', 151::numeric),
  ('THW-NUT-02', 138::numeric),
  ('THW-NUT-03', 167::numeric),
  ('THW-NUT-04', 226::numeric),
  ('THW-NUT-05', 115::numeric),
  ('THW-NUT-06', NULL::numeric)
) as v(sku, cost)
join public.products p on p.sku = v.sku
on conflict (product_id) do update set cost = excluded.cost, updated_at = now();

-- ⚠️ خطوة مهمة: بعد إنشاء حسابك في Supabase -> Authentication -> Users
-- شغّل السطر ده في SQL Editor (مع تغيير الإيميل لإيميلك) لتصبح أنت الأدمن الوحيد الذي يرى التكلفة:
--
-- insert into public.user_roles (user_id, role)
-- select id, 'admin' from auth.users where email = 'YOUR_ADMIN_EMAIL@tahweega.com'
-- on conflict (user_id) do update set role = 'admin';
