-- Migration 0003: Multi-Images Experience Storage (PGLite local)
-- NOTE: allow_download et images sont déjà dans 0001_initial.sql
-- Ce fichier est un no-op pour PGLite (storage & RLS sont sur Supabase remote uniquement).
-- Garde uniquement des opérations idempotentes pour ne pas casser le démarrage.
SELECT 1; -- placeholder — pas de DDL supplémentaire nécessaire localement
