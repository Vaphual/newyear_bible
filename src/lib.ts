import { createClient } from '@supabase/supabase-js';
export type Language = 'en'|'zom'|'my';
export const languages: {code:Language;label:string}[]=[{code:'en',label:'English'},{code:'zom',label:'Zomi'},{code:'my',label:'မြန်မာ'}];
export const configured=!!(import.meta.env.VITE_SUPABASE_URL && import.meta.env.VITE_SUPABASE_ANON_KEY);
export const supabase=configured?createClient(import.meta.env.VITE_SUPABASE_URL,import.meta.env.VITE_SUPABASE_ANON_KEY,{auth:{persistSession:true,detectSessionInUrl:true,autoRefreshToken:true,storage:{getItem:(key:string)=>localStorage.getItem(key)??sessionStorage.getItem(key),setItem:(key:string,value:string)=>{const persistent=localStorage.getItem('fgaim-remember')!=='false';(persistent?localStorage:sessionStorage).setItem(key,value);(persistent?sessionStorage:localStorage).removeItem(key)},removeItem:(key:string)=>{localStorage.removeItem(key);sessionStorage.removeItem(key)}}}}):null;
export type Translation={full_text:string;highlighted_phrase:string;translation_source:string;reference?:string};
export type Assignment={id:string;verse_id:string;year:number;reference_snapshot:string;translations_snapshot:Partial<Record<Language,Translation>>};
export const preview:Assignment={id:'preview',verse_id:'PSA-023-001',year:2027,reference_snapshot:'Psalm 23:1',translations_snapshot:{en:{full_text:'The LORD is my shepherd; I shall not want.',highlighted_phrase:'My Shepherd',translation_source:'King James Version · design preview only'}}};
export function errorMessage(e:unknown){return e instanceof Error?e.message:typeof e==='object'&&e&&'message'in e?String(e.message):'Something went wrong. Please try again.'}
