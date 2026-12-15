export type Reception='pickup'|'delivery';
export type ChickenCut='wings'|'breast';
export type SaleDate={id:string;label:string;short:string;deadline:string;details:string;delivery:boolean;open:boolean};
export const saleDates:SaleDate[]=[
 {id:'2026-12-25',label:'Noël',short:'25 DÉC.',deadline:'24 décembre à 12 h',details:'Récupération sur place avant 14 h',delivery:false,open:true},
 {id:'2026-12-31',label:'Réveillon',short:'31 DÉC.',deadline:'30 décembre à 12 h',details:'À partir de 14 h • retrait ou livraison',delivery:true,open:true},
 {id:'2027-01-01',label:'Nouvel An',short:'1er JANV.',deadline:'30 décembre à 12 h',details:'Avant 14 h • retrait ou livraison',delivery:true,open:true}
];
export const chickenPricePerGram=42;
export function calculate(weight:number,reception:Reception,_cut:ChickenCut='breast'){const chicken=weight*chickenPricePerGram;const delivery=reception==='delivery'?4000:0;const deposit=Math.ceil(chicken/2);return {chicken,delivery,total:chicken+delivery,deposit,balance:chicken+delivery-deposit};}
export function formatAr(value:number){return new Intl.NumberFormat('fr-FR').format(value)+' Ar';}
