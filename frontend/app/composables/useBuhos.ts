export const useBuhos=()=>{
 const supabase=useSupabaseClient<any>()
 const user=useSupabaseUser()
 const profile=useState<any>('buhos-profile',()=>null)
 async function loadProfile(){if(!user.value){profile.value=null;return null}const {data,error}=await supabase.from('profiles').select('*').eq('id',user.value.id).maybeSingle();if(error)throw error;profile.value=data;return data}
 async function rpc(name:string,args:Record<string,any>={}){const {data,error}=await supabase.rpc(name,args);if(error)throw error;return data}
 async function signedPhoto(path:string){const {data,error}=await supabase.storage.from('job-photos').createSignedUrl(path,3600);if(error)throw error;return data.signedUrl}
 return {supabase,user,profile,loadProfile,rpc,signedPhoto}
}
