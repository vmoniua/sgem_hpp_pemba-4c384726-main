# Deploy (Netlify e Vercel)

## Variáveis obrigatórias

No **Supabase** → Settings → API, copie:

| Variável | Valor |
|----------|--------|
| `VITE_SUPABASE_URL` | Project URL |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | anon / public key |

> No Vite, estas variáveis são embutidas **no build**. Depois de as adicionar no painel, faça **Redeploy** (não basta guardar sem novo build).

---

## Netlify

1. **Build command:** `npm run build`
2. **Publish directory:** `dist`
3. **Node:** 20 (já definido em `netlify.toml`)
4. **Environment variables:** `VITE_SUPABASE_URL`, `VITE_SUPABASE_PUBLISHABLE_KEY`
5. Se aparecer **Access Denied**:
   - Confirme que o deploy terminou com sucesso (Deploy log sem erros).
   - Publish directory tem de ser `dist`, não a raiz do repositório.
   - Se o repositório tiver pasta aninhada, defina **Base directory** para a pasta que contém `package.json` e `netlify.toml`.
   - Desative proteção por palavra-passe em *Site configuration → Access control* se estiver ativa.

O ficheiro `netlify.toml` na raiz do projeto já configura SPA e headers.

---

## Vercel

1. **Framework Preset:** Other (ou deixe o `vercel.json` controlar o build)
2. **Build Command:** `npm run build` (não use `vite build` a seco — dá erro 127)
3. **Install Command:** `npm install`
4. **Output Directory:** `dist`
5. **Environment variables** (Production e Preview): as duas `VITE_*` acima
6. No painel Vercel → Settings → General, apague overrides antigos de Build/Install se existirem.
7. O ficheiro `vercel.json` configura rewrites para o React Router.

**Erro `vite: command not found`:** o Vercel estava a chamar `vite build` sem `npm run`. Faça push desta correção ou defina manualmente Build Command = `npm run build`.

Se a página ficar em branco, quase sempre faltam as variáveis `VITE_*` no build. Com a correção recente, verá um ecrã “Configuração necessária” em vez de página vazia.

---

## Teste local antes do deploy

```bash
cp .env.example .env.local
# Edite .env.local com os valores reais
npm run build
npm run preview
```

Abra o URL do preview e confirme que o login carrega.
