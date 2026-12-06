// ============================================================
// GANTI DUA NILAI INI dengan milik proyek Supabase kamu sendiri.
// Ada di: Supabase Dashboard > Project Settings > API
// ============================================================
const SUPABASE_URL = 'GANTI_DENGAN_SUPABASE_URL';
const SUPABASE_ANON_KEY = 'GANTI_DENGAN_SUPABASE_ANON_KEY';

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: { persistSession: true, autoRefreshToken: true }
});

export function periodeSekarang() {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
}

export function labelPeriode(periode) {
  const bulan = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];
  const [y, m] = periode.split('-');
  return `${bulan[parseInt(m, 10) - 1]} ${y}`;
}

export function labelStatus(status) {
  return {
    menunggu: 'Menunggu dicek',
    disetujui: 'Disetujui',
    ditolak: 'Ditolak',
    perlu_kirim_ulang: 'Perlu kirim ulang'
  }[status] || status;
}
