// ============================================================
// supabase.js — CellCom Birthday Notify | UCAO-ISAET
// Connexion à la base de données Supabase + toutes les fonctions
// ============================================================

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

// ⚠️  Remplacez ces valeurs par vos vraies clés Supabase
// Trouvez-les dans : Supabase > Project Settings > API
const SUPABASE_URL     = 'https://VOTRE-URL.supabase.co'
const SUPABASE_ANON_KEY = 'VOTRE-ANON-KEY'

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY)

// ─────────────────────────────────────────────
// MEMBRES
// ─────────────────────────────────────────────

/** Récupérer tous les membres */
export async function getMembres() {
  const { data, error } = await supabase
    .from('membres')
    .select('*')
    .order('nom', { ascending: true })
  if (error) { console.error('getMembres:', error); return [] }
  return data || []
}

/** Ajouter un membre */
export async function addMembre(membre) {
  const { error } = await supabase.from('membres').insert(membre)
  if (error) { console.error('addMembre:', error); return false }
  return true
}

/** Modifier un membre */
export async function updateMembre(id, fields) {
  const { error } = await supabase
    .from('membres').update(fields).eq('id', id)
  if (error) { console.error('updateMembre:', error); return false }
  return true
}

/** Supprimer un membre */
export async function deleteMembre(id) {
  const { error } = await supabase
    .from('membres').delete().eq('id', id)
  if (error) { console.error('deleteMembre:', error); return false }
  return true
}

/** Importer plusieurs membres d'un coup (upsert = évite les doublons) */
export async function importMembres(list) {
  const { error } = await supabase
    .from('membres')
    .upsert(list, { onConflict: 'id' })
  if (error) { console.error('importMembres:', error); return { ok: false, error } }
  return { ok: true }
}

/** Anniversaires du jour */
export async function getBirthdaysToday() {
  const today = new Date()
  const month = today.getMonth() + 1
  const day   = today.getDate()
  const { data, error } = await supabase
    .from('membres')
    .select('*')
    .filter('dob', 'not.is', null)
  if (error) { console.error('getBirthdaysToday:', error); return [] }
  return (data || []).filter(m => {
    if (!m.dob) return false
    const d = new Date(m.dob)
    return d.getMonth() + 1 === month && d.getDate() === day
  })
}

/** Anniversaires du mois */
export async function getBirthdaysThisMonth() {
  const month = new Date().getMonth() + 1
  const { data, error } = await supabase
    .from('membres').select('*')
  if (error) return []
  return (data || []).filter(m => m.dob && new Date(m.dob).getMonth() + 1 === month)
}

// ─────────────────────────────────────────────
// JOURNAL
// ─────────────────────────────────────────────

/** Récupérer tout le journal */
export async function getJournal(filter = 'all') {
  let query = supabase.from('journal').select('*').order('created_at', { ascending: false })
  const today = new Date().toISOString().split('T')[0]
  if (filter === 'today') query = query.eq('date', today)
  else if (filter === 'month') {
    const y = new Date().getFullYear(), m = String(new Date().getMonth()+1).padStart(2,'0')
    query = query.gte('date', `${y}-${m}-01`).lte('date', `${y}-${m}-31`)
  }
  else if (filter === 'year') {
    const y = new Date().getFullYear()
    query = query.gte('date', `${y}-01-01`).lte('date', `${y}-12-31`)
  }
  else if (filter === 'sent')  query = query.eq('statut', 'Envoyé')
  else if (filter === 'err')   query = query.neq('statut', 'Envoyé')
  const { data, error } = await query
  if (error) { console.error('getJournal:', error); return [] }
  return data || []
}

/** Ajouter une entrée au journal */
export async function addJournalEntry(entry) {
  const { error } = await supabase.from('journal').insert(entry)
  if (error) { console.error('addJournalEntry:', error); return false }
  return true
}

/** Vider l'historique */
export async function clearJournal() {
  const { error } = await supabase.from('journal').delete().neq('id', 0)
  if (error) { console.error('clearJournal:', error); return false }
  return true
}

// ─────────────────────────────────────────────
// REALTIME (mises à jour en direct)
// ─────────────────────────────────────────────

/** Écouter les changements sur la table membres en temps réel */
export function subscribeMembres(callback) {
  return supabase
    .channel('membres-changes')
    .on('postgres_changes', { event: '*', schema: 'public', table: 'membres' }, callback)
    .subscribe()
}
