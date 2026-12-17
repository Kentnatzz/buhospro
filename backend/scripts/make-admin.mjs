import { createClient } from '@supabase/supabase-js'
const { SUPABASE_URL: url, SUPABASE_SECRET_KEY: key } = process.env
const email = process.argv[2]?.trim().toLowerCase()
if (!url || !key) { console.error('Missing SUPABASE_URL or SUPABASE_SECRET_KEY'); process.exit(1) }
if (!email) { console.error('Usage: pnpm make-admin someone@example.com'); process.exit(1) }
const db = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } })
const { data, error } = await db.from('profiles').update({ role: 'admin' }).eq('email', email).select('email,full_name,role')
if (error) { console.error('Failed:', error.message); process.exit(1) }
if (!data?.length) { console.error(`No account found for ${email}. The person must sign up first.`); process.exit(1) }
console.log(`${data[0].full_name || data[0].email} is now an admin.`)
