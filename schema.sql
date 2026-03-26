-- ============================================================
-- schema.sql — CellCom Birthday Notify | UCAO-ISAET
-- À exécuter dans : Supabase > SQL Editor > New Query
-- ============================================================

-- 1. TABLE MEMBRES
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS membres (
  id          TEXT PRIMARY KEY,
  prenom      TEXT NOT NULL,
  nom         TEXT NOT NULL,
  email       TEXT NOT NULL,
  profession  TEXT,
  dob         DATE,
  adresse     TEXT,
  classe      TEXT,
  sent        BOOLEAN DEFAULT FALSE,
  created_at  TIMESTAMPTZ DEFAULT NOW(),
  updated_at  TIMESTAMPTZ DEFAULT NOW()
);

-- 2. TABLE JOURNAL
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS journal (
  id          SERIAL PRIMARY KEY,
  date        DATE NOT NULL DEFAULT CURRENT_DATE,
  dest        TEXT,
  membre_id   TEXT REFERENCES membres(id) ON DELETE SET NULL,
  classe      TEXT,
  type_envoi  TEXT CHECK (type_envoi IN ('Auto', 'Manuel', 'Groupé')),
  statut      TEXT DEFAULT 'Envoyé',
  created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- 3. INDEX pour les requêtes d'anniversaire (performance)
-- ─────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_membres_dob_month
  ON membres (EXTRACT(MONTH FROM dob), EXTRACT(DAY FROM dob));

CREATE INDEX IF NOT EXISTS idx_journal_date
  ON journal (date DESC);

CREATE INDEX IF NOT EXISTS idx_membres_profession
  ON membres (profession);

-- 4. FONCTION : anniversaires du jour
-- ─────────────────────────────────────────────
CREATE OR REPLACE FUNCTION anniversaires_du_jour(p_month INT, p_day INT)
RETURNS SETOF membres AS $$
  SELECT * FROM membres
  WHERE EXTRACT(MONTH FROM dob) = p_month
    AND EXTRACT(DAY FROM dob)   = p_day
  ORDER BY nom;
$$ LANGUAGE sql STABLE;

-- 5. FONCTION : mise à jour automatique du champ updated_at
-- ─────────────────────────────────────────────
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER membres_updated_at
  BEFORE UPDATE ON membres
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- 6. ROW LEVEL SECURITY (sécurité par ligne)
-- ─────────────────────────────────────────────
ALTER TABLE membres ENABLE ROW LEVEL SECURITY;
ALTER TABLE journal ENABLE ROW LEVEL SECURITY;

-- Autoriser la lecture publique (l'app utilise la clé anon)
CREATE POLICY "Lecture publique membres"
  ON membres FOR SELECT USING (true);

CREATE POLICY "Écriture publique membres"
  ON membres FOR ALL USING (true);

CREATE POLICY "Lecture publique journal"
  ON journal FOR SELECT USING (true);

CREATE POLICY "Écriture publique journal"
  ON journal FOR ALL USING (true);

-- 7. DONNÉES DE TEST (optionnel — à supprimer en production)
-- ─────────────────────────────────────────────
INSERT INTO membres (id, prenom, nom, email, profession, dob, adresse, classe, sent)
VALUES
  ('ETU-2024-001', 'Léopold',  'Senghor', 'l.senghor@ucao.sn', 'Étudiant',  '1999-03-18', 'Dakar',       'Licence 3 Informatique', false),
  ('ETU-2024-002', 'Aminata',  'Diallo',  'a.diallo@ucao.sn',  'Étudiant',  '2000-04-05', 'Thiès',       'Master 1 Gestion',       false),
  ('ETU-2024-003', 'Ibrahima', 'Fall',    'i.fall@ucao.sn',    'Étudiant',  '2001-03-21', 'Saint-Louis', 'Licence 2 Droit',        false),
  ('ADM-001',      'Moussa',   'Ndiaye',  'm.ndiaye@ucao.sn',  'Professeur','1975-07-14', 'Dakar',       'Département Sciences',   true),
  ('ADM-002',      'Fatou',    'Mbaye',   'f.mbaye@ucao.sn',   'Secrétaire','1988-12-01', 'Dakar',       'Scolarité',              false),
  ('ADM-003',      'Omar',     'Sy',      'o.sy@ucao.sn',      'Doyen',     '1965-04-20', 'Saint-Louis', 'Direction',              true)
ON CONFLICT (id) DO NOTHING;
