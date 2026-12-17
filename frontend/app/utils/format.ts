export const money=(n:number|string|null|undefined)=>new Intl.NumberFormat('en-PH',{style:'currency',currency:'PHP',maximumFractionDigits:2}).format(Number(n||0))
export const date=(v:string|null|undefined)=>v?new Date(`${v.slice(0,10)}T12:00:00`).toLocaleDateString('en-PH',{year:'numeric',month:'short',day:'numeric'}):'—'
export const todayPH=()=>new Intl.DateTimeFormat('en-CA',{timeZone:'Asia/Manila'}).format(new Date())
