import { createClient } from '@supabase/supabase-js'
const { SUPABASE_URL: url, SUPABASE_SECRET_KEY: key } = process.env
if (!url || !key) { console.error('Missing SUPABASE_URL or SUPABASE_SECRET_KEY in backend/.env'); process.exit(1) }
const supabase = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } })
for (const table of ['profiles','services','crews','jobs','payments','job_updates']) {
  const { count, error } = await supabase.from(table).select('*', { count: 'exact', head: true })
  if (error) { console.error(`Problem with ${table}:`, error.message); process.exit(1) }
  console.log(`OK ${table.padEnd(12)} ${count} row(s)`)
}
console.log('Connected to Supabase!')
