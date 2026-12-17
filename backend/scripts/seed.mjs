import { createClient } from '@supabase/supabase-js'
const e = process.env
const required = ['SUPABASE_URL','SUPABASE_SECRET_KEY','SEED_ADMIN_EMAIL','SEED_ADMIN_PASSWORD','SEED_FOREMAN_EMAIL','SEED_FOREMAN_PASSWORD','SEED_CUSTOMER_EMAIL','SEED_CUSTOMER_PASSWORD']
const missing = required.filter(k => !e[k])
if (missing.length) { console.error('Missing in backend/.env:', missing.join(', ')); process.exit(1) }
const db = createClient(e.SUPABASE_URL,e.SUPABASE_SECRET_KEY,{auth:{persistSession:false,autoRefreshToken:false}})
async function user(email,password,name,role) {
  let { data, error } = await db.auth.admin.createUser({email,password,email_confirm:true,user_metadata:{full_name:name}})
  let id = data?.user?.id
  if (error) {
    const { data: p, error: pe } = await db.from('profiles').select('id').eq('email',email.toLowerCase()).maybeSingle()
    if (pe || !p) throw error
    id=p.id
  }
  const {error: re}=await db.from('profiles').update({role,full_name:name}).eq('id',id)
  if(re) throw re
  return id
}
const admin=await user(e.SEED_ADMIN_EMAIL,e.SEED_ADMIN_PASSWORD,'BuhosPro Admin','admin')
const foreman=await user(e.SEED_FOREMAN_EMAIL,e.SEED_FOREMAN_PASSWORD,'Ruben','foreman')
const customer=await user(e.SEED_CUSTOMER_EMAIL,e.SEED_CUSTOMER_PASSWORD,'Liza','customer')
const services=[
 ['Driveway concreting','Concrete driveway and access paths','Class A (1:2:4)',10,6500,8000,9],
 ['Floor slab','Residential and commercial floor slabs','Class A (1:2:4)',10,6200,7500,9],
 ['Footings','Concrete foundation footings','Class AA (1:1.5:3)',30,7500,10000,12],
 ['Sidewalk','Walkways and pathways','Class B (1:2.5:5)',8,5400,6000,7.5],
 ['Lean concrete','Leveling and blinding layer','Class C (1:3:6)',5,4800,5000,6],
 ['Concrete columns','Structural columns and beams','Class AA (1:1.5:3)',20,7800,10000,12]
]
for(let i=0;i<services.length;i++){
 const s=services[i]
 const {error}=await db.from('services').upsert({name:s[0],description:s[1],mix_class:s[2],default_thickness_cm:s[3],rate_per_cubic_m:s[4],minimum_charge:s[5],cement_bags_per_m3:s[6],sand_m3_per_m3:.5,gravel_m3_per_m3:1,is_active:true,sort_order:i},{onConflict:'name'})
 if(error) throw error
}
const {data:crew,error:ce}=await db.from('crews').upsert({name:'Crew Alpha',foreman_id:foreman,contact_phone:'09170000002',members:'Ruben, Jun, Toto',is_active:true},{onConflict:'name'}).select('id').single()
if(ce) throw ce
console.log('Demo accounts, services and Crew Alpha are ready. Admin:',e.SEED_ADMIN_EMAIL,'Customer:',e.SEED_CUSTOMER_EMAIL,'Foreman:',e.SEED_FOREMAN_EMAIL)
console.log('Sample jobs can be created through the customer estimator. This seed script is safe to rerun.')
