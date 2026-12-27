function [out_text, matrices] = crystal2fem(excel_file, sheet_name, mat_name, euler_angles, target_soft, mat_id, output_file)
% CRYSTAL2FEM Поворачивает тензоры монокристалла на углы Эйлера (Z-X-Z) и экспортирует для COMSOL или ANSYS.
% Поддерживаемые классы симметрии: '32' (Quartz), '3m' (LiNbO3), '6mm' (ZnO, AlN), '43m' (GaAs), '23' (BGO).
%
% Примеры вызова:
%   % 1. Пленка AlN (0, 0, 0) для COMSOL:
%   crystal2fem('My_Crystal_DB.xlsx', 1, 'AlN', [0, 0, 0], 'comsol', 1, 'aln.txt');
%
%   % 2. Срез (110) или повернутый GaAs (0, 45, 0) для ANSYS APDL:
%   crystal2fem('My_Crystal_DB.xlsx', 1, 'GaAs', [0, 45, 0], 'ansys', 1, 'gaas_45.mac');

if nargin < 2 || isempty(sheet_name),   sheet_name = 1; end
if nargin < 4 || isempty(euler_angles), euler_angles = [0, 0, 0]; end
if nargin < 5 || isempty(target_soft),  target_soft = 'comsol'; end
if nargin < 6 || isempty(mat_id),       mat_id = 1; end
if nargin < 7,                          output_file = ''; end

% 1. ЧТЕНИЕ ТАБЛИЦЫ ИЗ EXCEL
if ischar(sheet_name) || isstring(sheet_name)
    available_sheets = sheetnames(excel_file);
    if ~ismember(string(sheet_name), available_sheets)
        error('Лист "%s" не найден. Доступные листы: %s', sheet_name, strjoin(available_sheets, ', '));
    end
end

opts = detectImportOptions(excel_file, 'Sheet', sheet_name);
opts.VariableNamingRule = 'preserve';
T = readtable(excel_file, opts);

idx = find(strcmpi(strtrim(string(T.Material)), strtrim(string(mat_name))), 1);
if isempty(idx)
    error('Кристалл "%s" не найден в столбце Material.', mat_name);
end

row = T(idx, :);
eps0 = 8.8541878e-12;

% Определение класса симметрии
sym_class = strtrim(string(row.Class));
if iscell(sym_class), sym_class = sym_class{1}; end

% Базовые константы
rho     = get_num(row, 'rho', true);
c11     = get_num(row, 'c11', true);
c12     = get_num(row, 'c12', true);
c13     = get_num(row, 'c13', false, c12); % Для кубических c13 = c12
c14     = get_num(row, 'c14', false, 0);   % Для 6mm и кубических c14 = 0
c33     = get_num(row, 'c33', false, c11); % Для кубических c33 = c11
c44     = get_num(row, 'c44', true);
eps11_S = get_num(row, 'eps11_S', true);
eps33_S = get_num(row, 'eps33_S', false, eps11_S);

% 2. СБОРКА БАЗОВЫХ ТЕНЗОРОВ В НОТАЦИИ ФОЙГТА (0, 0, 0)
switch string(sym_class)
    case "32" % Тригональный (Quartz)
        c = [c11,  c12, c13,  c14,  0,    0;
            c12,  c11, c13, -c14,  0,    0;
            c13,  c13, c33,  0,    0,    0;
            c14, -c14, 0,    c44,  0,    0;
            0,    0,   0,    0,    c44,  c14;
            0,    0,   0,    0,    c14, (c11 - c12)/2];

        e11 = get_num(row, 'e11', true);
        e14 = get_num(row, 'e14', true);
        e = [e11, -e11, 0, e14,  0,    0;
            0,    0,   0, 0,   -e14, -e11;
            0,    0,   0, 0,    0,    0];

    case "3m" % Тригональный (LiNbO3, LiTaO3)
        c = [c11,  c12, c13,  c14,  0,    0;
            c12,  c11, c13, -c14,  0,    0;
            c13,  c13, c33,  0,    0,    0;
            c14, -c14, 0,    c44,  0,    0;
            0,    0,   0,    0,    c44,  c14;
            0,    0,   0,    0,    c14, (c11 - c12)/2];

        e15 = get_num(row, 'e15', true);
        e22 = get_num(row, 'e22', true);
        e31 = get_num(row, 'e31', false, 0);
        e33 = get_num(row, 'e33', true);
        e = [0,    0,   0,   0,   e15, -e22;
            -e22,  e22, 0,   e15, 0,    0;
            e31,  e31, e33, 0,   0,    0];

    case "6mm" % Гексагональный (ZnO, AlN, CdS)
        c = [c11, c12, c13, 0,   0,   0;
            c12, c11, c13, 0,   0,   0;
            c13, c13, c33, 0,   0,   0;
            0,   0,   0,   c44, 0,   0;
            0,   0,   0,   0,   c44, 0;
            0,   0,   0,   0,   0,  (c11 - c12)/2];

        e15 = get_num(row, 'e15', true);
        e31 = get_num(row, 'e31', true);
        e33 = get_num(row, 'e33', true);
        e = [0,   0,   0,   0,   e15, 0;
            0,   0,   0,   e15, 0,   0;
            e31, e31, e33, 0,   0,   0];

    case {"43m", "23"} % Кубический (GaAs, InP, BGO)
        c = [c11, c12, c12, 0,   0,   0;
            c12, c11, c12, 0,   0,   0;
            c12, c12, c11, 0,   0,   0;
            0,   0,   0,   c44, 0,   0;
            0,   0,   0,   0,   c44, 0;
            0,   0,   0,   0,   0,   c44];

        e14 = get_num(row, 'e14', true);
        e = [0,   0,   0,   e14, 0,   0;
            0,   0,   0,   0,   e14, 0;
            0,   0,   0,   0,   0,   e14];

    otherwise
        error('Неподдерживаемый класс "%s". Используйте: 32, 3m, 6mm, 43m или 23.', sym_class);
end

eps = diag([eps11_S, eps11_S, eps33_S]);

% 3. МАТРИЦА ПОВОРОТА R (Z-X-Z) И МАТРИЦА БОНДА M
ang1 = euler_angles(1);
ang2 = euler_angles(2);
ang3 = euler_angles(3);

Rz1 = [ cosd(ang1), sind(ang1), 0; -sind(ang1), cosd(ang1), 0; 0, 0, 1];
Rx2 = [ 1, 0, 0; 0, cosd(ang2), sind(ang2); 0, -sind(ang2), cosd(ang2)];
Rz3 = [ cosd(ang3), sind(ang3), 0; -sind(ang3), cosd(ang3), 0; 0, 0, 1];

R = Rz3 * Rx2 * Rz1;

M = [R(1,1)^2,      R(1,2)^2,      R(1,3)^2,      2*R(1,2)*R(1,3),               2*R(1,3)*R(1,1),               2*R(1,1)*R(1,2);
    R(2,1)^2,      R(2,2)^2,      R(2,3)^2,      2*R(2,2)*R(2,3),               2*R(2,3)*R(2,1),               2*R(2,1)*R(2,2);
    R(3,1)^2,      R(3,2)^2,      R(3,3)^2,      2*R(3,2)*R(3,3),               2*R(3,3)*R(3,1),               2*R(3,1)*R(3,2);
    R(2,1)*R(3,1), R(2,2)*R(3,2), R(2,3)*R(3,3), R(2,2)*R(3,3) + R(2,3)*R(3,2), R(2,1)*R(3,3) + R(2,3)*R(3,1), R(2,2)*R(3,1) + R(2,1)*R(3,2);
    R(3,1)*R(1,1), R(3,2)*R(1,2), R(3,3)*R(1,3), R(1,2)*R(3,3) + R(1,3)*R(3,2), R(1,3)*R(3,1) + R(1,1)*R(3,3), R(1,1)*R(3,2) + R(1,2)*R(3,1);
    R(1,1)*R(2,1), R(1,2)*R(2,2), R(1,3)*R(2,3), R(1,2)*R(2,3) + R(1,3)*R(2,2), R(1,3)*R(2,1) + R(1,1)*R(2,3), R(1,1)*R(2,2) + R(1,2)*R(2,1)];

% Повернутые тензоры в нотации Фойгта / COMSOL (сдвиги: yz, xz, xy)
epsRot = R * eps * R';
cRot   = M * c * M';
eRot   = R * e * M';

% Очистка машинного нуля
epsRot(abs(epsRot) < 1e-12) = 0;
cRot(abs(cRot) < 1e-3)      = 0;
eRot(abs(eRot) < 1e-12)     = 0;

matrices = struct('cRot', cRot, 'eRot', eRot, 'epsRot', epsRot, 'R', R, 'M', M, 'rho', rho);

% 4. ФОРМИРОВАНИЕ ВЫВОДА ДЛЯ COMSOL ИЛИ ANSYS
lines = {};
switch lower(strtrim(target_soft))
    case 'comsol'
        lines{end+1} = sprintf('COMSOL Multiphysics Crystal Data: %s [%s] (Euler: %.2f, %.2f, %.2f)', mat_name, sym_class, ang1, ang2, ang3);
        lines{end+1} = 'Voigt order: xx, yy, zz, yz, xz, xy';
        lines{end+1} = '';
        lines{end+1} = sprintf('Density (rho) [kg/m^3]:\n%g\n', rho);
        lines{end+1} = 'Elasticity matrix (cE) [Pa] (6x6):';
        for r = 1:6
            lines{end+1} = sprintf('%.6E\t%.6E\t%.6E\t%.6E\t%.6E\t%.6E', cRot(r, :));
        end
        lines{end+1} = '';
        lines{end+1} = 'Coupling matrix (e) [C/m^2] (3x6):';
        for r = 1:3
            lines{end+1} = sprintf('%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f', eRot(r, :));
        end
        lines{end+1} = '';
        lines{end+1} = 'Relative permittivity (epsS / eps0) [1] (3x3):';
        for r = 1:3
            lines{end+1} = sprintf('%.5f\t%.5f\t%.5f', epsRot(r, :));
        end

    case 'ansys'
        % Перестановка сдвигов из Фойгта (4:yz, 5:xz, 6:xy) в ANSYS (4:xy, 5:yz, 6:xz)
        ansys_idx = [1, 2, 3, 6, 4, 5];
        c_ans = cRot(ansys_idx, ansys_idx);
        e_ans = eRot(:, ansys_idx)'; % В ANSYS матрица e имеет размер 6x3

        lines{end+1} = sprintf('/com  %s [%s]   Euler Z-X-Z: (%.2f, %.2f, %.2f)', mat_name, sym_class, ang1, ang2, ang3);
        lines{end+1} = '';
        lines{end+1} = '/com  Stiffness (Full 21 constants)';
        lines{end+1} = sprintf('TB,   ANEL,   %d,     1,     0', mat_id);
        lines{end+1} = sprintf('TBDATA,  1,  %.4E, %.4E, %.4E, %.4E, %.4E, %.4E', c_ans(1, 1:6));
        lines{end+1} = sprintf('TBDATA,  7,  %.4E, %.4E, %.4E, %.4E, %.4E',       c_ans(2, 2:6));
        lines{end+1} = sprintf('TBDATA, 12,  %.4E, %.4E, %.4E, %.4E',             c_ans(3, 3:6));
        lines{end+1} = sprintf('TBDATA, 16,  %.4E, %.4E, %.4E',                   c_ans(4, 4:6));
        lines{end+1} = sprintf('TBDATA, 19,  %.4E, %.4E',                         c_ans(5, 5:6));
        lines{end+1} = sprintf('TBDATA, 21,  %.4E',                               c_ans(6, 6));
        lines{end+1} = '';
        lines{end+1} = '/com  Piezo matrix';
        lines{end+1} = sprintf('TB,   PIEZ,   %d', mat_id);
        e_vec = reshape(e_ans', [], 1);
        for k = 1:length(e_vec)
            if abs(e_vec(k)) > 1e-9
                lines{end+1} = sprintf('TBDATA, %2d,  %.5f', k, e_vec(k));
            end
        end
        lines{end+1} = '';
        lines{end+1} = '/com  Anisotropic Permittivity (DPER)';
        lines{end+1} = sprintf('EMUNIT, EPZRO, %.2E', eps0);
        lines{end+1} = sprintf('TB,   DPER,   %d', mat_id);
        lines{end+1} = sprintf('TBDATA,  1,  %.5f, %.5f, %.5f, %.5f, %.5f, %.5f', ...
            epsRot(1,1), epsRot(2,2), epsRot(3,3), epsRot(1,2), epsRot(2,3), epsRot(1,3));
        lines{end+1} = '';
        lines{end+1} = '/com  Density';
        lines{end+1} = sprintf('MP,   DENS,   %d,   %g', mat_id, rho);

    otherwise
        error('Неверный формат "%s". Выберите ''comsol'' или ''ansys''.', target_soft);
end
out_text = strjoin(lines, newline);
fprintf('%s\n', out_text);
if ~isempty(output_file)
    fid = fopen(output_file, 'w');
    fprintf(fid, '%s\n', out_text);
    fclose(fid);
    fprintf('\n[OK] Файл успешно сохранен: %s\n', output_file);
end
end
%% Вспомогательная функция чтения чисел
function val = get_num(row, col_name, is_required, default_val)
if nargin < 4, default_val = NaN; end
if ~ismember(col_name, row.Properties.VariableNames)
    if is_required
        error('Отсутствует обязательный столбец "%s".', col_name);
    else
        val = default_val;
        return;
    end
end
raw_val = row.(col_name);
if iscell(raw_val), raw_val = raw_val{1}; end
if isnumeric(raw_val)
    val = double(raw_val);
elseif ischar(raw_val) || isstring(raw_val)
    val = str2double(strrep(strtrim(string(raw_val)), ',', '.'));
else
    val = NaN;
end
if isnan(val)
    if is_required
        error('Некорректное значение в столбце "%s".', col_name);
    else
        val = default_val;
    end
end
end