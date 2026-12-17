export type Service={id:number;name:string;description?:string;mix_class:string;default_thickness_cm:number;rate_per_cubic_m:number;minimum_charge:number;cement_bags_per_m3:number;sand_m3_per_m3:number;gravel_m3_per_m3:number}
const round=(n:number,d=2)=>Math.round((n+Number.EPSILON)*10**d)/10**d
export function calculateEstimate(s:Service,length:number,width:number,thickness:number,pieces:number){
 const area=round(length*width*pieces,2), volume=round(length*width*pieces*thickness/100,3)
 return {area,volume,amount:Math.max(round(volume*s.rate_per_cubic_m,2),Number(s.minimum_charge||0)),cement:Math.ceil(volume*s.cement_bags_per_m3*1.05),sand:round(volume*s.sand_m3_per_m3*1.05,2),gravel:round(volume*s.gravel_m3_per_m3*1.05,2)}
}
