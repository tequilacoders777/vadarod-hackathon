import {readFile,mkdir,writeFile} from 'node:fs/promises';
const root=new URL('../',import.meta.url);
const folder=new URL('supabase/functions/finpilot/',root);
const files=await Promise.all(['policy.ts','openrouter.ts','cors.ts','index.ts'].map(name=>readFile(new URL(name,folder),'utf8')));
const code=files.map(text=>text.replace(/^import[^;]+from\s+["']\.\/[^"']+["'];\s*$/gm,'')).join('\n');
await mkdir(new URL('supabase/.temp/',root),{recursive:true});
await writeFile(new URL('supabase/.temp/finpilot.ts',root),code);
console.log('Prepared supabase/.temp/finpilot.ts');
