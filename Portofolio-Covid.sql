use portofolioProject;

select *
from portofolioProject.coviddeaths
where continent is not null
order by location asc;


select Location, date, total_cases, new_cases, total_deaths, population
from portofolioProject.coviddeaths
where continent is not null
order by 1,2;

-- looking at Total Cases vs Total Deaths -- 
-- show likelihood of dying if you contract covid in your country --
select Location, date, total_cases, total_deaths,(total_deaths/total_cases)*100 as death_percentage
from portofolioProject.coviddeaths
-- where location like '%state%' 
order by 1,2;

-- looking at the total cases vs population -- 
select Location, date, total_cases, population,(total_cases /population )*100 as cases_percentage
from portofolioProject.coviddeaths
order by 1;

-- Looking at countries with highest infection rate compared to population --
select Location, population, MAX(total_cases) as highest_infection_count,MAX((total_cases /population)*100 ) as percent_of_population_infected
from portofolioProject.coviddeaths
group by location, population
order by percent_of_population_infected desc;

-- Showing countries with the highest death count per population
select Location, max(total_deaths) as total_death_count
from portofolioProject.coviddeaths
where continent is not null and iso_code not like 'OWID%'
group by Location
order by total_death_count desc;

-- Showing the continent with the highest death count
select continent, max(total_deaths) as total_death_count
from portofolioProject.coviddeaths
where continent is not null 
group by continent
order by total_death_count desc;


-- Global numbers --
select DATE_FORMAT(STR_TO_DATE(date, '%d/%m/%Y'), '%Y-%m-%d') AS date_formatted, sum(new_cases) as total_cases, sum(new_deaths) as total_death, sum(new_deaths) / sum(new_cases) *100 as death_percentage
from portofolioProject.coviddeaths
-- where location like '%state%' 
where continent is not null 
group by date
order by 1,2;

select sum(new_cases) as total_cases, sum(new_deaths) as total_death, sum(new_deaths) / sum(new_cases) *100 as death_percentage
from portofolioProject.coviddeaths
-- where location like '%state%' 
where continent is not null 
-- group by date
order by 1,2;

-- Looking at total location vs vacination

select dea.continent, dea.location, dea.date, dea.population, vac.new_vaccinations 
from portofolioProject.covidvaccinations vac
join portofolioProject.coviddeaths dea
	on dea.location = vac.location
	and dea.date = vac.date
where dea.continent is not null
order by 1,2,3;

with PopsVsVac (continent, location, date, population, new_vaccinations ,rollingPeopleVaccinated)
as
(
select dea.continent, dea.location, dea.date, dea.population, vac.new_vaccinations,
 SUM(cast(vac.new_vaccinations as SIGNED)) over (partition by dea.location order by dea.location, dea.date) as rollingPeopleVaccinated
from portofolioProject.coviddeaths as dea
join portofolioProject.covidvaccinations as vac
	on vac.location = dea.location
	and vac.date = dea.date
where dea.continent is not null
)

select *, (rollingPeopleVaccinated/population)*100
from PopsVsVac
-- USE CTE untuk membuat kolom baru

-- Create Temp Table
-- drop table percentPopulationVacinated;
create table percentPopulationVacinated
(
Continent nvarchar(255),
location nvarchar(255),
date date,
population numeric,
new_vaccinations numeric,
rollingPeopleVaccinated numeric
)
desc percentPopulationVacinated;

insert into percentPopulationVacinated
select dea.continent, dea.location, dea.date, dea.population, vac.new_vaccinations,
 SUM(cast(vac.new_vaccinations as INT)) over (partition by dea.location order by dea.location, dea.date) as rollingPeopleVaccinated
from portofolioProject.coviddeaths as dea
join portofolioProject.covidvaccinations as vac
	on vac.location = dea.location
	and vac.date = dea.date
where dea.continent is not null;

-- Perbaikan kode diatas
INSERT INTO percentPopulationVacinated
  (Continent, location, date, population, new_vaccinations, rollingPeopleVaccinated)
SELECT
  d.continent,
  d.location,
  d.dt,                              -- << gunakan tanggal yang sudah diparse
  d.population,
  v.new_vaccinations_num,
  SUM(v.new_vaccinations_num) OVER (
    PARTITION BY d.location
    ORDER BY d.location, d.dt        -- << order pakai tanggal yang sudah diparse
  ) AS rollingPeopleVaccinated
FROM (
  SELECT
    dea.continent,
    dea.location,
    /* Normalisasi tanggal deaths */
    COALESCE(
      STR_TO_DATE(REPLACE(TRIM(dea.date), '/', '-'), '%d-%m-%Y'),
      STR_TO_DATE(TRIM(dea.date), '%Y-%m-%d'),
      STR_TO_DATE(TRIM(dea.date), '%d-%m-%Y %H:%i:%s'),
      STR_TO_DATE(TRIM(dea.date), '%Y-%m-%d %H:%i:%s')
    ) AS dt,
    CAST(NULLIF(REPLACE(TRIM(dea.population), ',', ''), '') AS DECIMAL(20,0)) AS population
  FROM portofolioProject.coviddeaths dea
  WHERE dea.continent IS NOT NULL
) d
JOIN (
  SELECT
    vac.location,
    /* Normalisasi tanggal vaccinations */
    COALESCE(
      STR_TO_DATE(REPLACE(TRIM(vac.date), '/', '-'), '%d-%m-%Y'),
      STR_TO_DATE(TRIM(vac.date), '%Y-%m-%d'),
      STR_TO_DATE(TRIM(vac.date), '%d-%m-%Y %H:%i:%s'),
      STR_TO_DATE(TRIM(vac.date), '%Y-%m-%d %H:%i:%s')
    ) AS dt,
    vac.new_vaccinations AS new_vaccinations_raw,
    CAST(NULLIF(REPLACE(TRIM(vac.new_vaccinations), ',', ''), '') AS UNSIGNED) AS new_vaccinations_num
  FROM portofolioProject.covidvaccinations vac
) v
  ON v.location = d.location
 AND v.dt       = d.dt               -- << JOIN juga pakai tanggal yang sudah diparse
WHERE d.dt IS NOT NULL               -- << buang baris gagal parse
  AND v.dt IS NOT NULL;

select *, (rollingPeopleVaccinated/population)*100
from percentPopulationVacinated

-- Membuat view untuk bisa digunakan pada visualisasi tools
CREATE OR REPLACE VIEW v_deaths_norm AS
SELECT
  dea.continent,
  dea.location,
  COALESCE(
    STR_TO_DATE(REPLACE(TRIM(dea.`date`), '/', '-'), '%d-%m-%Y'),
    STR_TO_DATE(TRIM(dea.`date`), '%Y-%m-%d'),
    STR_TO_DATE(TRIM(dea.`date`), '%d-%m-%Y %H:%i:%s'),
    STR_TO_DATE(TRIM(dea.`date`), '%Y-%m-%d %H:%i:%s')
  ) AS dt,
  CAST(NULLIF(REPLACE(TRIM(dea.population), ',', ''), '') AS DECIMAL(20,0)) AS population
FROM portofolioProject.coviddeaths dea
WHERE dea.continent IS NOT NULL;

CREATE OR REPLACE VIEW v_vacc_norm AS
SELECT
  vac.location,
  COALESCE(
    STR_TO_DATE(REPLACE(TRIM(vac.`date`), '/', '-'), '%d-%m-%Y'),
    STR_TO_DATE(TRIM(vac.`date`), '%Y-%m-%d'),
    STR_TO_DATE(TRIM(vac.`date`), '%d-%m-%Y %H:%i:%s'),
    STR_TO_DATE(TRIM(vac.`date`), '%Y-%m-%d %H:%i:%s')
  ) AS dt,
  /* angka bersih untuk disimpan/dipakai agregasi */
  CAST(NULLIF(REPLACE(TRIM(vac.new_vaccinations), ',', ''), '') AS UNSIGNED) AS new_vaccinations_num
FROM portofolioProject.covidvaccinations vac;

CREATE OR REPLACE VIEW v_percentPopulationVacinated AS
SELECT
  d.continent                         AS Continent,
  d.location                          AS location,
  d.dt                                AS `date`,
  d.population                        AS population,
  v.new_vaccinations_num              AS new_vaccinations,
  SUM(v.new_vaccinations_num) OVER (
    PARTITION BY d.location
    ORDER BY d.location, d.dt
  )                                   AS rollingPeopleVaccinated,
  /* hindari divide-by-zero */
  (SUM(v.new_vaccinations_num) OVER (
     PARTITION BY d.location ORDER BY d.location, d.dt
   ) / NULLIF(d.population, 0)) * 100 AS percentVaccinated
FROM v_deaths_norm d
JOIN v_vacc_norm  v
  ON v.location = d.location
 AND v.dt       = d.dt
WHERE d.dt IS NOT NULL
  AND v.dt IS NOT NULL;
SELECT * FROM v_percentPopulationVacinated LIMIT 0, 5000;
select * from percentPopulationVacinated;

