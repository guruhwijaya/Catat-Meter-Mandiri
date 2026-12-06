-- ============================================================
-- METER MANDIRI — Skema Database (jalankan di Supabase SQL Editor)
-- Jalankan file ini SEKALI SAJA, urut dari atas ke bawah.
-- ============================================================

create extension if not exists pgcrypto;

-- ------------------------------------------------------------
-- TABEL
-- ------------------------------------------------------------

create table if not exists pelanggan (
  nomor_pelanggan text primary key,     -- contoh: '045' atau '045A' kalau nama kembar
  nama text not null,
  alamat text,
  nomor_hp text,                        -- cuma data profil, BUKAN login
  aktif boolean not null default true
);

create table if not exists admin_whitelist (
  email text primary key
);

create table if not exists kode_klaim (
  kode text primary key,
  nomor_pelanggan text not null references pelanggan(nomor_pelanggan),
  dipakai boolean not null default false,
  dibuat_oleh uuid,
  dibuat_at timestamptz not null default now()
);

create table if not exists akun_pelanggan_link (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  nomor_pelanggan text not null references pelanggan(nomor_pelanggan),
  dibuat_at timestamptz not null default now(),
  unique (user_id, nomor_pelanggan)
);

create table if not exists bacaan_meter (
  id uuid primary key default gen_random_uuid(),
  nomor_pelanggan text not null references pelanggan(nomor_pelanggan),
  periode text not null,                -- format 'YYYY-MM'
  angka_meter numeric not null,
  foto_url text,
  status text not null default 'menunggu'
    check (status in ('menunggu','disetujui','ditolak','perlu_kirim_ulang')),
  janggal boolean not null default false,
  dikirim_oleh uuid,
  dikirim_at timestamptz not null default now(),
  diproses_oleh uuid,
  diproses_at timestamptz,
  catatan_admin text,
  unique (nomor_pelanggan, periode)
);

-- ------------------------------------------------------------
-- FUNGSI BANTU: apakah email user saat ini admin?
-- ------------------------------------------------------------
create or replace function is_admin()
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (
    select 1 from admin_whitelist a
    where a.email = (select email from auth.users where id = auth.uid())
  );
$$;

-- ------------------------------------------------------------
-- RLS
-- ------------------------------------------------------------
alter table pelanggan enable row level security;
alter table kode_klaim enable row level security;
alter table akun_pelanggan_link enable row level security;
alter table bacaan_meter enable row level security;
alter table admin_whitelist enable row level security;

-- pelanggan: lihat pelanggan sendiri, atau semua kalau admin
create policy pelanggan_select on pelanggan for select
  using (
    is_admin()
    or nomor_pelanggan in (
      select nomor_pelanggan from akun_pelanggan_link where user_id = auth.uid()
    )
  );

-- hanya admin yang boleh insert/update pelanggan lewat client
create policy pelanggan_admin_write on pelanggan for all
  using (is_admin()) with check (is_admin());

-- kode_klaim: hanya admin yang bisa lihat/buat langsung
create policy kode_klaim_admin on kode_klaim for all
  using (is_admin()) with check (is_admin());

-- akun_pelanggan_link: user lihat link miliknya sendiri
create policy link_select on akun_pelanggan_link for select
  using (user_id = auth.uid() or is_admin());

-- bacaan_meter: pelanggan lihat punya sendiri, admin lihat semua
create policy bacaan_select on bacaan_meter for select
  using (
    is_admin()
    or nomor_pelanggan in (
      select nomor_pelanggan from akun_pelanggan_link where user_id = auth.uid()
    )
  );

-- admin boleh update status (setujui/tolak/minta ulang)
create policy bacaan_admin_update on bacaan_meter for update
  using (is_admin()) with check (is_admin());

-- admin_whitelist: hanya admin yang bisa lihat daftar ini
create policy admin_whitelist_select on admin_whitelist for select
  using (is_admin());

-- ------------------------------------------------------------
-- RPC: klaim_kode — pelanggan menautkan akun pakai kode klaim
-- ------------------------------------------------------------
create or replace function klaim_kode(kode_input text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_nomor text;
begin
  select nomor_pelanggan into v_nomor
  from kode_klaim
  where kode = kode_input and dipakai = false
  for update;

  if v_nomor is null then
    raise exception 'Kode klaim tidak ditemukan atau sudah dipakai';
  end if;

  insert into akun_pelanggan_link (user_id, nomor_pelanggan)
  values (auth.uid(), v_nomor)
  on conflict do nothing;

  update kode_klaim set dipakai = true where kode = kode_input;

  return v_nomor;
end;
$$;

-- ------------------------------------------------------------
-- RPC: kirim_bacaan — pelanggan mengirim/mengoreksi bacaan meter
-- Berisi semua aturan bisnis: cek kepemilikan, cek angka turun,
-- cek lonjakan janggal, satu bacaan per periode.
-- ------------------------------------------------------------
create or replace function kirim_bacaan(
  nomor_pelanggan_input text,
  angka_input numeric,
  foto_url_input text
)
returns table (status text, janggal boolean)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_periode text := to_char(now(), 'YYYY-MM');
  v_existing record;
  v_prev_angka numeric;
  v_rata numeric;
  v_janggal boolean := false;
  v_status text := 'disetujui';
begin
  -- pastikan akun ini memang tertaut ke nomor pelanggan tsb
  if not exists (
    select 1 from akun_pelanggan_link
    where user_id = auth.uid() and nomor_pelanggan = nomor_pelanggan_input
  ) then
    raise exception 'Akun ini tidak tertaut ke nomor pelanggan tersebut';
  end if;

  -- cek apakah bulan ini sudah ada bacaan
  select * into v_existing from bacaan_meter
  where nomor_pelanggan = nomor_pelanggan_input and periode = v_periode;

  if found and v_existing.status not in ('menunggu') then
    raise exception 'Bacaan bulan ini sudah diproses (%), tidak bisa diubah lagi', v_existing.status;
  end if;

  -- angka bulan sebelumnya (bacaan disetujui terakhir)
  select angka_meter into v_prev_angka
  from bacaan_meter
  where nomor_pelanggan = nomor_pelanggan_input
    and status = 'disetujui'
    and periode < v_periode
  order by periode desc
  limit 1;

  if v_prev_angka is not null and angka_input < v_prev_angka then
    raise exception 'Angka meter (%) tidak boleh lebih kecil dari bacaan sebelumnya (%)', angka_input, v_prev_angka;
  end if;

  -- rata-rata pemakaian 3 bulan terakhir, buat deteksi lonjakan
  select avg(b.angka_meter - lag_angka) into v_rata
  from (
    select angka_meter,
           lag(angka_meter) over (order by periode) as lag_angka
    from bacaan_meter
    where nomor_pelanggan = nomor_pelanggan_input and status = 'disetujui'
    order by periode desc
    limit 4
  ) b
  where lag_angka is not null;

  if v_prev_angka is not null and v_rata is not null and v_rata > 0
     and (angka_input - v_prev_angka) > (v_rata * 2.5) then
    v_janggal := true;
    v_status := 'menunggu';
  end if;

  insert into bacaan_meter (
    nomor_pelanggan, periode, angka_meter, foto_url,
    status, janggal, dikirim_oleh, dikirim_at
  ) values (
    nomor_pelanggan_input, v_periode, angka_input, foto_url_input,
    v_status, v_janggal, auth.uid(), now()
  )
  on conflict (nomor_pelanggan, periode) do update
    set angka_meter = excluded.angka_meter,
        foto_url = excluded.foto_url,
        status = excluded.status,
        janggal = excluded.janggal,
        dikirim_at = now();

  return query select v_status, v_janggal;
end;
$$;

-- ------------------------------------------------------------
-- STORAGE: bucket foto meter + kebijakan akses
-- Bucket 'foto-meter' dibuat manual lewat dashboard (lihat README),
-- tapi kebijakan di bawah ini jalankan lewat SQL editor.
-- ------------------------------------------------------------
create policy "foto_meter_insert_milik_sendiri"
on storage.objects for insert
with check (
  bucket_id = 'foto-meter'
  and exists (
    select 1 from akun_pelanggan_link
    where user_id = auth.uid()
      and nomor_pelanggan = (storage.foldername(name))[1]
  )
);

create policy "foto_meter_select"
on storage.objects for select
using (
  bucket_id = 'foto-meter'
  and (
    is_admin()
    or exists (
      select 1 from akun_pelanggan_link
      where user_id = auth.uid()
        and nomor_pelanggan = (storage.foldername(name))[1]
    )
  )
);
