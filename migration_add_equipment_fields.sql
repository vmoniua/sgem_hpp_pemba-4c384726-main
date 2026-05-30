-- =====================================================
-- MIGRATION: Adicionar campos faltantes na tabela equipments
-- e criar tabela rooms
-- =====================================================
-- Execute este script no SQL Editor do Supabase
-- para atualizar o banco de dados existente
-- =====================================================

-- 1. Criar tabela rooms (se não existir)
CREATE TABLE IF NOT EXISTS public.rooms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  sector_id UUID REFERENCES public.sectors(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 2. Adicionar campos faltantes na tabela equipments
ALTER TABLE public.equipments 
  ADD COLUMN IF NOT EXISTS room_id UUID REFERENCES public.rooms(id),
  ADD COLUMN IF NOT EXISTS manufacturing_year INTEGER,
  ADD COLUMN IF NOT EXISTS installation_year INTEGER;

-- 3. Habilitar RLS na tabela rooms
ALTER TABLE public.rooms ENABLE ROW LEVEL SECURITY;

-- 4. Criar políticas RLS para rooms
DO $$
BEGIN
  -- Política de visualização
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE schemaname = 'public' 
    AND tablename = 'rooms' 
    AND policyname = 'Authenticated users can view rooms'
  ) THEN
    CREATE POLICY "Authenticated users can view rooms" 
      ON public.rooms 
      FOR SELECT 
      TO authenticated 
      USING (true);
  END IF;

  -- Política de gerenciamento (apenas admins)
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE schemaname = 'public' 
    AND tablename = 'rooms' 
    AND policyname = 'Admins can manage rooms'
  ) THEN
    CREATE POLICY "Admins can manage rooms" 
      ON public.rooms 
      FOR ALL 
      TO authenticated 
      USING (public.has_role(auth.uid(), 'admin'));
  END IF;
END $$;

-- 5. Criar trigger para updated_at na tabela rooms
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger 
    WHERE tgname = 'update_rooms_updated_at'
  ) THEN
    CREATE TRIGGER update_rooms_updated_at 
      BEFORE UPDATE ON public.rooms 
      FOR EACH ROW 
      EXECUTE FUNCTION public.update_updated_at_column();
  END IF;
END $$;

-- 6. Adicionar rooms à publicação realtime
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rooms;
  END IF;
END $$;

-- =====================================================
-- FIM DA MIGRATION
-- =====================================================
-- Verifique se todas as alterações foram aplicadas corretamente
-- executando: SELECT * FROM information_schema.columns WHERE table_name = 'equipments';
-- =====================================================

