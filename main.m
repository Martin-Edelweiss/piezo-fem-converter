%% ГЛАВНЫЙ СКРИПТ ГЕНЕРАЦИИ СВОЙСТВ ПЬЕЗОМАТЕРИАЛОВ ДЛЯ ANSYS И COMSOL
clear; clc;

% Имена файлов баз данных
piezo_db   = 'My_Piezo_DB.xlsx';
crystal_db = 'My_Crystal_DB.xlsx';

% Создадим отдельную папку для сгенерированных файлов, чтобы не засорять проект
out_dir = 'Exported_Materials';
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

fprintf('=== ЗАПУСК ПАКЕТНОЙ КОНВЕРТАЦИИ МАТЕРИАЛОВ ===\n\n');

%% 1. ПЬЕЗОКЕРАМИКА И ПОЛИМЕРЫ (Из базы My_Piezo_DB.xlsx)
fprintf('--- 1. Пьезокерамика (ANSYS и COMSOL) ---\n');

% Пример 1.1: PZT-5H с поляризацией вдоль Z для ANSYS (ID материала = 1)
piezo2ansys(piezo_db, 1, 'PZT-5H', 'Z', 1, fullfile(out_dir, 'PZT5H_Z_ansys.mac'));

% Пример 1.2: Pz26 с поляризацией вдоль X для ANSYS (ID материала = 2)
piezo2ansys(piezo_db, 1, 'Pz26', 'X', 2, fullfile(out_dir, 'Pz26_X_ansys.mac'));

% Пример 1.3: PZT-4 с поляризацией вдоль Z для COMSOL
piezo2comsol(piezo_db, 1, 'PZT-4', 'Z', fullfile(out_dir, 'PZT4_Z_comsol.txt'));

% Пример 1.4: Гибкая пьезопленка PVDF (ось Z) для COMSOL
piezo2comsol(piezo_db, 1, 'PVDF', 'Z', fullfile(out_dir, 'PVDF_Z_comsol.txt'));


%% 2. МОНОКРИСТАЛЛЫ С ЗАДАННЫМИ УГЛАМИ ЭЙЛЕРА (Из базы My_Crystal_DB.xlsx)
fprintf('\n--- 2. Монокристаллы по стандартным углам Эйлера ---\n');

% Пример 2.1: ST-X срез кварца (0, -47.25, 0) для COMSOL
crystal2fem(crystal_db, 1, 'Quartz', [0, -47.25, 0], 'comsol', 1, fullfile(out_dir, 'Quartz_STX_comsol.txt'));

% Пример 2.2: Срез YX-128° ниобата лития (0, 38, 0) для ANSYS (ID = 3)
crystal2fem(crystal_db, 1, 'LiNbO3', [0, 38, 0], 'ansys', 3, fullfile(out_dir, 'LiNbO3_YX128_ansys.mac'));

% Пример 2.3: Срез X-112°Y танталата лития (90, 90, 112) для COMSOL
crystal2fem(crystal_db, 1, 'LiTaO3', [90, 90, 112], 'comsol', 1, fullfile(out_dir, 'LiTaO3_X112Y_comsol.txt'));


%% 3. МОНОКРИСТАЛЛЫ ПО ИНДЕКСАМ МИЛЛЕРА И МИЛЛЕРА-БРАВЕ (Связка miller2euler + crystal2fem)
fprintf('\n--- 3. Монокристаллы по индексам среза (hkl / hkil) ---\n');

% Пример 3.1: A-plane нитрида алюминия (11-20), волна вдоль оси c [0001] -> COMSOL
ang_aln = miller2euler([1 1 -2 0], [0 0 0 1]);
crystal2fem(crystal_db, 1, 'AlN', ang_aln, 'comsol', 1, fullfile(out_dir, 'AlN_A_plane_comsol.txt'));

% Пример 3.2: R-plane кварца (10-11), наклонный срез (требуется отношение c/a = 1.100) -> ANSYS
ang_q_r = miller2euler([1 0 -1 1], [], 1.100);
crystal2fem(crystal_db, 1, 'Quartz', ang_q_r, 'ansys', 4, fullfile(out_dir, 'Quartz_R_plane_ansys.mac'));

% Пример 3.3: Срез (110) кубического GaAs, направление волны [001] -> COMSOL
ang_gaas = miller2euler([1 1 0], [0 0 1]);
crystal2fem(crystal_db, 1, 'GaAs', ang_gaas, 'comsol', 1, fullfile(out_dir, 'GaAs_110_comsol.txt'));

% Пример 3.4: Срез (111) кубического BGO, направление волны [1-10] -> ANSYS
ang_bgo = miller2euler([1 1 1], [1 -1 0]);
crystal2fem(crystal_db, 1, 'BGO', ang_bgo, 'ansys', 5, fullfile(out_dir, 'BGO_111_ansys.mac'));

fprintf('\n=== ГОТОВО! Все файлы сохранены в папку "%s" ===\n', out_dir);
