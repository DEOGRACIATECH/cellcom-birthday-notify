# 🎂 CellCom Birthday Notify — UCAO-ISAET

Application de gestion des notifications d'anniversaire pour l'université.

---

## 📁 Structure des fichiers

```
cellcom-birthday-notify/
├── index.html        ← Application principale (tout-en-un)
├── supabase.js       ← Fonctions de base de données (référence)
├── schema.sql        ← Script SQL à exécuter dans Supabase
├── vercel.json       ← Configuration déploiement Vercel
├── .env.example      ← Modèle de variables d'environnement
├── .gitignore        ← Fichiers exclus de GitHub
└── README.md         ← Ce fichier
```

---

## 🚀 Déploiement en 4 étapes

### ÉTAPE 1 — Supabase (base de données)

1. Allez sur **https://supabase.com** → créez un compte
2. Cliquez **New Project** → nommez-le `cellcom-birthday`
3. Attendez que le projet soit prêt (~2 min)
4. Menu gauche → **SQL Editor** → **New Query**
5. Copiez-collez tout le contenu de `schema.sql` → cliquez **Run**
6. Menu gauche → **Project Settings** → **API**
7. Notez :
   - `Project URL` → ex: `https://abcdefgh.supabase.co`
   - `anon public key` → commence par `eyJhbGci...`

### ÉTAPE 2 — Configurer les clés dans index.html

Ouvrez `index.html` avec un éditeur de texte (Notepad++, VS Code...).
Trouvez ces deux lignes (vers la ligne 400) et remplacez :

```javascript
const SUPABASE_URL      = 'https://VOTRE-URL.supabase.co'
const SUPABASE_ANON_KEY = 'VOTRE-ANON-KEY'
```

Par vos vraies valeurs :

```javascript
const SUPABASE_URL      = 'https://abcdefgh.supabase.co'
const SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...'
```

### ÉTAPE 3 — GitHub (hébergement du code)

1. Allez sur **https://github.com** → créez un compte
2. Cliquez **New repository** → nommez-le `cellcom-birthday-notify`
3. Uploadez tous les fichiers du projet :
   - Cliquez **uploading an existing file**
   - Glissez tous les fichiers → **Commit changes**

### ÉTAPE 4 — Vercel (mise en ligne)

1. Allez sur **https://vercel.com** → **Sign Up with GitHub**
2. **Add New Project** → **Import** votre repo `cellcom-birthday-notify`
3. Section **Environment Variables** → ajoutez :
   - `SUPABASE_URL` = votre URL Supabase
   - `SUPABASE_ANON_KEY` = votre clé anonyme
4. Cliquez **Deploy** → ✅ Votre app est en ligne !

Vous obtiendrez une URL comme :
```
https://cellcom-birthday-notify.vercel.app
```

---

## 🔐 Mot de passe administrateur

Le mot de passe par défaut est : **`CellComNotify1.0`**

Pour le changer, modifiez cette ligne dans `index.html` :
```javascript
const PW = 'CellComNotify1.0'
```

---

## 📧 Configuration de l'envoi automatique des mails

Pour que les mails partent **vraiment** chaque matin, il faut un service externe.
Recommandation : **Brevo (ex-Sendinblue)** — gratuit jusqu'à 300 mails/jour.

1. Créez un compte sur **https://brevo.com**
2. Récupérez votre clé API
3. Créez une **Edge Function** dans Supabase :
   - Menu → **Edge Functions** → **New Function** → nommez-la `send-birthday-emails`
   - Cette fonction sera appelée automatiquement chaque matin par un CRON job Supabase

Code de la Edge Function (Supabase → Edge Functions) :
```typescript
import { serve } from 'https://deno.land/std@0.168.0/http/server.ts'
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

serve(async () => {
  const db = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
  )

  const today = new Date()
  const month = today.getMonth() + 1
  const day   = today.getDate()

  // Récupérer les anniversaires du jour
  const { data: membres } = await db.from('membres')
    .select('*').eq('sent', false)

  const anniversaires = (membres || []).filter(m => {
    if (!m.dob) return false
    const d = new Date(m.dob)
    return d.getMonth() + 1 === month && d.getDate() === day
  })

  // Envoyer les mails via Brevo
  for (const m of anniversaires) {
    await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: {
        'api-key': Deno.env.get('BREVO_API_KEY')!,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({
        sender: { name: 'Administration UCAO-ISAET', email: 'notifications@ucao-isaet.sn' },
        to: [{ email: m.email, name: m.prenom + ' ' + m.nom }],
        subject: '🎂 Joyeux anniversaire ! — UCAO-ISAET',
        htmlContent: `<p>Bonjour Monsieur/Madame <strong>${m.prenom}</strong>,<br><br>
          en ce jour spécial de commémoration, toute l'administration de l'UCAO-ISAET
          ainsi que tous les membres de votre classe (${m.classe}), profitent de l'occasion
          pour vous souhaiter un joyeux et fructueux anniversaire.<br><br>
          Plein succès à vous et tout le meilleur.<br><br>
          Cordialement !<br>
          <em>Administration — UCAO-ISAET</em></p>`
      })
    })

    // Marquer comme envoyé + journaliser
    await db.from('membres').update({ sent: true }).eq('id', m.id)
    await db.from('journal').insert({
      date: today.toISOString().split('T')[0],
      dest: m.prenom + ' ' + m.nom,
      membre_id: m.id,
      classe: m.classe,
      type_envoi: 'Auto',
      statut: 'Envoyé'
    })
  }

  return new Response(JSON.stringify({ sent: anniversaires.length }), {
    headers: { 'Content-Type': 'application/json' }
  })
})
```

Puis activez le CRON dans Supabase → **Database** → **Extensions** → activez `pg_cron` :
```sql
SELECT cron.schedule(
  'send-birthday-emails-daily',
  '0 7 * * *',  -- Chaque jour à 7h00 UTC (8h00 Dakar)
  $$SELECT net.http_post(
    url := 'https://VOTRE-URL.supabase.co/functions/v1/send-birthday-emails',
    headers := '{"Authorization": "Bearer VOTRE-ANON-KEY"}'::jsonb
  )$$
);
```

---

## 💰 Coûts

| Service | Plan gratuit | Limite |
|---------|-------------|--------|
| Supabase | Free | 500 Mo, 50k req/mois |
| Vercel | Hobby | Illimité |
| GitHub | Free | Illimité |
| Brevo | Free | 300 mails/jour |

**Total : 0 € / mois** pour une université normale.

---

## 📞 Support

Application développée pour UCAO-ISAET.
Mot de passe : `CellComNotify1.0`
