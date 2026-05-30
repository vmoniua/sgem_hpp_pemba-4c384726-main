-- =====================================================
-- SCHEMA COMPLETO DO BANCO DE DADOS
-- Sistema de Gestão de Equipamentos e Manutenção Hospitalar
-- Hospital Provincial de Pemba
-- =====================================================

-- =====================================================
-- 1. TIPOS E ENUMS
-- =====================================================

-- Create app_role enum for user roles
CREATE TYPE public.app_role AS ENUM ('admin', 'tecnico', 'requisitante');

-- =====================================================
-- 2. TABELAS
-- =====================================================

-- Create profiles table
CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  email TEXT NOT NULL,
  phone TEXT,
  position TEXT,
  sector_id UUID REFERENCES public.sectors(id) ON DELETE SET NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create user_roles table (separate from profiles for security)
CREATE TABLE public.user_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  role app_role NOT NULL DEFAULT 'requisitante',
  UNIQUE (user_id, role)
);

-- Create sectors table
CREATE TABLE public.sectors (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create services table
CREATE TABLE public.services (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create rooms table
CREATE TABLE public.rooms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  sector_id UUID REFERENCES public.sectors(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create equipments table
CREATE TABLE public.equipments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  brand TEXT NOT NULL,
  model TEXT NOT NULL,
  nomenclature TEXT NOT NULL,
  requisition_number INTEGER NOT NULL,
  serial_number TEXT,
  sector_id UUID REFERENCES public.sectors(id),
  room_id UUID REFERENCES public.rooms(id),
  manufacturing_year INTEGER,
  installation_year INTEGER,
  status TEXT DEFAULT 'operacional',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create interventions table
CREATE TABLE public.interventions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  request_number TEXT NOT NULL UNIQUE,
  date DATE NOT NULL,
  execution_priority TEXT NOT NULL,
  sector_id UUID REFERENCES public.sectors(id),
  sector_responsible TEXT,
  room TEXT,
  contact TEXT,
  request_type TEXT NOT NULL,
  equipment_id UUID REFERENCES public.equipments(id) ON DELETE SET NULL,
  equipment_brand TEXT,
  equipment_serial_number TEXT,
  equipment_nomenclature TEXT,
  maintenance_type TEXT,
  fault_description TEXT,
  service_types TEXT[],
  problem_description TEXT,
  status TEXT DEFAULT 'pendente',
  requester TEXT,
  received_by TEXT,
  assigned_technician TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create work_sheets table
CREATE TABLE public.work_sheets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  intervention_id UUID REFERENCES public.interventions(id),
  work_number TEXT NOT NULL,
  technician TEXT,
  start_date TIMESTAMP WITH TIME ZONE,
  end_date TIMESTAMP WITH TIME ZONE,
  work_description TEXT,
  materials_used TEXT,
  observations TEXT,
  status TEXT DEFAULT 'em_andamento',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create equipment_history table
CREATE TABLE public.equipment_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  equipment_id UUID REFERENCES public.equipments(id) ON DELETE CASCADE,
  action TEXT NOT NULL,
  description TEXT,
  performed_by TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- =====================================================
-- 2.1. ÍNDICES PARA PERFORMANCE
-- =====================================================

-- Índices para foreign keys (melhoram performance de JOINs)
CREATE INDEX IF NOT EXISTS idx_profiles_sector_id ON public.profiles(sector_id);
CREATE INDEX IF NOT EXISTS idx_equipments_sector_id ON public.equipments(sector_id);
CREATE INDEX IF NOT EXISTS idx_equipments_room_id ON public.equipments(room_id);
CREATE INDEX IF NOT EXISTS idx_interventions_sector_id ON public.interventions(sector_id);
CREATE INDEX IF NOT EXISTS idx_interventions_equipment_id ON public.interventions(equipment_id);
CREATE INDEX IF NOT EXISTS idx_rooms_sector_id ON public.rooms(sector_id);
CREATE INDEX IF NOT EXISTS idx_work_sheets_intervention_id ON public.work_sheets(intervention_id);
CREATE INDEX IF NOT EXISTS idx_equipment_history_equipment_id ON public.equipment_history(equipment_id);

-- =====================================================
-- 3. ROW LEVEL SECURITY (RLS)
-- =====================================================

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sectors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.equipments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.interventions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.work_sheets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.equipment_history ENABLE ROW LEVEL SECURITY;

-- =====================================================
-- 4. FUNÇÕES
-- =====================================================

-- Create security definer function for role checking
CREATE OR REPLACE FUNCTION public.has_role(_user_id UUID, _role app_role)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles
    WHERE user_id = _user_id
      AND role = _role
  )
$$;

-- Trigger to create profile on user signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, name, email)
  VALUES (NEW.id, COALESCE(NEW.raw_user_meta_data ->> 'name', NEW.email), NEW.email);
  
  INSERT INTO public.user_roles (user_id, role)
  VALUES (NEW.id, 'requisitante');
  
  RETURN NEW;
END;
$$;

-- Function to update timestamps
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER 
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- =====================================================
-- 5. TRIGGERS
-- =====================================================

-- Trigger for creating profile on user signup
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Triggers for updating updated_at columns
CREATE TRIGGER update_profiles_updated_at 
  BEFORE UPDATE ON public.profiles 
  FOR EACH ROW 
  EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_equipments_updated_at 
  BEFORE UPDATE ON public.equipments 
  FOR EACH ROW 
  EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_interventions_updated_at 
  BEFORE UPDATE ON public.interventions 
  FOR EACH ROW 
  EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_work_sheets_updated_at 
  BEFORE UPDATE ON public.work_sheets 
  FOR EACH ROW 
  EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_rooms_updated_at 
  BEFORE UPDATE ON public.rooms 
  FOR EACH ROW 
  EXECUTE FUNCTION public.update_updated_at_column();

-- =====================================================
-- 6. POLÍTICAS RLS (ROW LEVEL SECURITY)
-- =====================================================

-- RLS Policies for profiles
CREATE POLICY "Users can view all profiles" 
  ON public.profiles 
  FOR SELECT 
  TO authenticated 
  USING (true);

CREATE POLICY "Users can update own profile" 
  ON public.profiles 
  FOR UPDATE 
  TO authenticated 
  USING (auth.uid() = id);

CREATE POLICY "Users can insert own profile" 
  ON public.profiles 
  FOR INSERT 
  TO authenticated 
  WITH CHECK (auth.uid() = id);

-- RLS Policies for user_roles (only admins can manage)
CREATE POLICY "Users can view own role" 
  ON public.user_roles 
  FOR SELECT 
  TO authenticated 
  USING (auth.uid() = user_id);

CREATE POLICY "Admins can view all roles" 
  ON public.user_roles 
  FOR SELECT 
  TO authenticated 
  USING (public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Admins can manage roles" 
  ON public.user_roles 
  FOR ALL 
  TO authenticated 
  USING (public.has_role(auth.uid(), 'admin'));

-- RLS Policies for sectors (all authenticated can read, admins can modify)
CREATE POLICY "Authenticated users can view sectors" 
  ON public.sectors 
  FOR SELECT 
  TO authenticated 
  USING (true);

CREATE POLICY "Admins can manage sectors" 
  ON public.sectors 
  FOR ALL 
  TO authenticated 
  USING (public.has_role(auth.uid(), 'admin'));

-- RLS Policies for services
CREATE POLICY "Authenticated users can view services" 
  ON public.services 
  FOR SELECT 
  TO authenticated 
  USING (true);

CREATE POLICY "Admins can manage services" 
  ON public.services 
  FOR ALL 
  TO authenticated 
  USING (public.has_role(auth.uid(), 'admin'));

-- RLS Policies for rooms
CREATE POLICY "Authenticated users can view rooms" 
  ON public.rooms 
  FOR SELECT 
  TO authenticated 
  USING (true);

CREATE POLICY "Admins can manage rooms" 
  ON public.rooms 
  FOR ALL 
  TO authenticated 
  USING (public.has_role(auth.uid(), 'admin'));

-- RLS Policies for equipments
CREATE POLICY "Authenticated users can view equipments" 
  ON public.equipments 
  FOR SELECT 
  TO authenticated 
  USING (true);

CREATE POLICY "Admins and technicians can manage equipments" 
  ON public.equipments 
  FOR ALL 
  TO authenticated 
  USING (public.has_role(auth.uid(), 'admin') OR public.has_role(auth.uid(), 'tecnico'));

-- RLS Policies for interventions
CREATE POLICY "Authenticated users can view interventions" 
  ON public.interventions 
  FOR SELECT 
  TO authenticated 
  USING (true);

CREATE POLICY "Authenticated users can create interventions" 
  ON public.interventions 
  FOR INSERT 
  TO authenticated 
  WITH CHECK (true);

CREATE POLICY "Admins and technicians can update interventions" 
  ON public.interventions 
  FOR UPDATE 
  TO authenticated 
  USING (public.has_role(auth.uid(), 'admin') OR public.has_role(auth.uid(), 'tecnico'));

-- RLS Policies for work_sheets
CREATE POLICY "Authenticated users can view work_sheets" 
  ON public.work_sheets 
  FOR SELECT 
  TO authenticated 
  USING (true);

CREATE POLICY "Technicians can manage work_sheets" 
  ON public.work_sheets 
  FOR ALL 
  TO authenticated 
  USING (public.has_role(auth.uid(), 'admin') OR public.has_role(auth.uid(), 'tecnico'));

-- RLS Policies for equipment_history
CREATE POLICY "Authenticated users can view equipment_history" 
  ON public.equipment_history 
  FOR SELECT 
  TO authenticated 
  USING (true);

CREATE POLICY "Technicians can add equipment_history" 
  ON public.equipment_history 
  FOR INSERT 
  TO authenticated 
  WITH CHECK (public.has_role(auth.uid(), 'admin') OR public.has_role(auth.uid(), 'tecnico'));

-- =====================================================
-- 7. DADOS INICIAIS (SEEDS)
-- =====================================================

-- Insert default sectors
INSERT INTO public.sectors (name, description) VALUES
  ('UTI Neonatal', 'Unidade de Terapia Intensiva Neonatal'),
  ('Pediatria Geral', 'Enfermaria Pediátrica'),
  ('Emergência Pediátrica', 'Pronto Socorro Infantil'),
  ('Berçário', 'Berçário e Alojamento Conjunto');

-- Insert default services
INSERT INTO public.services (name) VALUES
  ('Canalização'),
  ('Eletricidade'),
  ('Eletromedicina'),
  ('Refrigeração'),
  ('Carpintaria'),
  ('Pintura');

-- =====================================================
-- 8. REALTIME (PUBLICAÇÕES)
-- =====================================================

-- Enable realtime for tables (idempotent - only adds if not already in publication)
DO $$
BEGIN
  -- Add sectors to realtime publication if not already added
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables 
    WHERE pubname = 'supabase_realtime' 
    AND schemaname = 'public' 
    AND tablename = 'sectors'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.sectors;
  END IF;

  -- Add services to realtime publication if not already added
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables 
    WHERE pubname = 'supabase_realtime' 
    AND schemaname = 'public' 
    AND tablename = 'services'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.services;
  END IF;

  -- Add rooms to realtime publication if not already added
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables 
    WHERE pubname = 'supabase_realtime' 
    AND schemaname = 'public' 
    AND tablename = 'rooms'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rooms;
  END IF;

  -- Add equipments to realtime publication if not already added
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables 
    WHERE pubname = 'supabase_realtime' 
    AND schemaname = 'public' 
    AND tablename = 'equipments'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.equipments;
  END IF;

  -- Add interventions to realtime publication if not already added
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables 
    WHERE pubname = 'supabase_realtime' 
    AND schemaname = 'public' 
    AND tablename = 'interventions'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.interventions;
  END IF;

  -- Add work_sheets to realtime publication if not already added
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables 
    WHERE pubname = 'supabase_realtime' 
    AND schemaname = 'public' 
    AND tablename = 'work_sheets'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.work_sheets;
  END IF;
END $$;

-- =====================================================
-- FIM DO SCHEMA
-- =====================================================

-- NOTAS:
-- 1. Este script cria toda a estrutura do banco de dados
-- 2. Execute este script no SQL Editor do Supabase
-- 3. Certifique-se de que o RLS está habilitado
-- 4. Os dados iniciais (setores e serviços) serão inseridos automaticamente
-- 5. O trigger handle_new_user criará automaticamente perfis e roles para novos usuários

