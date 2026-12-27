function matrices = piezo2comsol(excel_file, sheet_name, mat_name, pol_axis, output_file)
% PIEZO2COMSOL Конвертирует константы пьезоматериала из Excel в формат для COMSOL Multiphysics.
%
% Синтаксис:
%   matrices = piezo2comsol(excel_file, sheet_name, mat_name, pol_axis, output_file)
%
% Описание:
%   Функция считывает исходные данные (s^E, d, eps^T) из таблицы Excel, 
%   пересчитывает их в формулировку Stress-Charge (c^E, e, eps^S) с учетом 
%   стандартного порядка сдвигов Фойгта для COMSOL (yz, xz, xy) и выводит 
%   таблицы для удобного копирования в интерфейс COMSOL.
%
% Входные параметры:
%   excel_file  - Имя или полный путь к Excel-файлу (например, 'My_Piezo_DB.xlsx').
%   sheet_name  - Номер листа (например, 1) или его название (по умолчанию: 1).
%   mat_name    - Название материала из столбца 'Material' (например, 'PZT-5H').
%   pol_axis    - Ось поляризации материала: 'Z', 'Y' или 'X' (по умолчанию: 'Z').
%   output_file - Имя выходного текстового файла, например 'pzt5h_comsol.txt'.
%                 Если не указано или пусто (''), файл на диске не создается.
%
% Выходные параметры:
%   matrices    - Структура с матрицами в нотации COMSOL (cE, e, epsS_rel, sE, d, epsT_rel, rho).
%
% Примеры использования:
%   % 1. Сохранение таблиц в текстовый файл для вставки в COMSOL:
%   piezo2comsol('My_Piezo_DB.xlsx', 1, 'PZT-5H', 'Z', 'pzt5h_comsol.txt');
%
%   % 2. Вывод в командное окно MATLAB (по умолчанию ось Z):
%   mats = piezo2comsol('My_Piezo_DB.xlsx', 1, 'Pz26');

    if nargin < 2 || isempty(sheet_name), sheet_name = 1; end
    if nargin < 4 || isempty(pol_axis), pol_axis = 'Z'; end
    if nargin < 5, output_file = ''; end

    % Проверка существования листа
    if ischar(sheet_name) || isstring(sheet_name)
        available_sheets = sheetnames(excel_file);
        if ~ismember(string(sheet_name), available_sheets)
            error('Лист "%s" не найден. Доступные листы: %s', ...
                  sheet_name, strjoin(available_sheets, ', '));
        end
    end

    % 1. ЧТЕНИЕ ТАБЛИЦЫ
    opts = detectImportOptions(excel_file, 'Sheet', sheet_name);
    opts.VariableNamingRule = 'preserve';
    T = readtable(excel_file, opts);

    idx = find(strcmpi(strtrim(string(T.Material)), strtrim(string(mat_name))), 1);
    if isempty(idx)
        error('Материал "%s" не найден в столбце Material.', mat_name);
    end

    row = T(idx, :);
    eps0 = 8.8541878e-12;

    rho         = get_num(row, 'rho', true);
    d31         = get_num(row, 'd31', true);
    d33         = get_num(row, 'd33', true);
    d15         = get_num(row, 'd15', true);
    s11         = get_num(row, 's11', true);
    s33         = get_num(row, 's33', true);
    s12         = get_num(row, 's12', true);
    s13         = get_num(row, 's13', true);
    s44         = get_num(row, 's44', true);
    eps11_T_rel = get_num(row, 'eps11_T', true);
    eps33_T_rel = get_num(row, 'eps33_T', true);

    s66 = get_num(row, 's66', false);
    if isnan(s66)
        s66 = 2 * (s11 - s12);
    end

    % 2. СБОРКА МАТРИЦ В НОТАЦИИ COMSOL / ФОЙГТА (сдвиги: 4->yz, 5->xz, 6->xy)
    sE = zeros(6, 6);
    d  = zeros(3, 6); % В COMSOL матрица связи d имеет размер 3x6
    
    switch upper(strtrim(pol_axis))
        case 'Z'
            sE(1:3, 1:3) = [s11, s12, s13; s12, s11, s13; s13, s13, s33];
            sE(4,4) = s44; % сдвиг yz
            sE(5,5) = s44; % сдвиг xz
            sE(6,6) = s66; % сдвиг xy
            
            d(3,1) = d31; d(3,2) = d31; d(3,3) = d33;
            d(2,4) = d15; % поле Y -> сдвиг yz
            d(1,5) = d15; % поле X -> сдвиг xz
            
            epsT_rel = diag([eps11_T_rel, eps11_T_rel, eps33_T_rel]);

        case 'Y'
            sE(1:3, 1:3) = [s11, s13, s12; s13, s33, s13; s12, s13, s11];
            sE(4,4) = s44; % сдвиг yz
            sE(5,5) = s66; % сдвиг xz
            sE(6,6) = s44; % сдвиг xy
            
            d(2,1) = d31; d(2,2) = d33; d(2,3) = d31;
            d(3,4) = d15; % поле Z -> сдвиг yz
            d(1,6) = d15; % поле X -> сдвиг xy
            
            epsT_rel = diag([eps11_T_rel, eps33_T_rel, eps11_T_rel]);

        case 'X'
            sE(1:3, 1:3) = [s33, s13, s13; s13, s11, s12; s13, s12, s11];
            sE(4,4) = s66; % сдвиг yz
            sE(5,5) = s44; % сдвиг xz
            sE(6,6) = s44; % сдвиг xy
            
            d(1,1) = d33; d(1,2) = d31; d(1,3) = d31;
            d(3,5) = d15; % поле Z -> сдвиг xz
            d(2,6) = d15; % поле Y -> сдвиг xy
            
            epsT_rel = diag([eps33_T_rel, eps11_T_rel, eps11_T_rel]);

        otherwise
            error('Ось поляризации должна быть Z, Y или X.');
    end

    % 3. МАТРИЧНЫЙ ПЕРЕСЧЕТ (ФОРМУЛИРОВКА STRESS-CHARGE)
    epsT     = epsT_rel * eps0;
    cE       = inv(sE);               % Матрица жесткости c^E [Па] (6x6)
    e        = d * cE;                % Пьезоконстанты e [Кл/м^2] (3x6)
    epsS     = epsT - d * (e');       % Проницаемость при пост. деформации [Ф/м] (3x3)
    epsS_rel = epsS / eps0;           % Относительная проницаемость (3x3)

    matrices = struct('cE', cE, 'e', e, 'epsS_rel', epsS_rel, ...
                      'sE', sE, 'd', d, 'epsT_rel', epsT_rel, 'rho', rho);

    % 4. ФОРМИРОВАНИЕ ТЕКСТА ДЛЯ КОПИРОВАНИЯ В COMSOL
    lines = {};
    lines{end+1} = sprintf('====================================================================');
    lines{end+1} = sprintf('COMSOL Multiphysics Material Data: %s (%s-polarized)', mat_name, upper(pol_axis));
    lines{end+1} = sprintf('Voigt order: xx, yy, zz, yz, xz, xy');
    lines{end+1} = sprintf('====================================================================');
    lines{end+1} = '';
    lines{end+1} = sprintf('Density (rho) [kg/m^3]:');
    lines{end+1} = sprintf('%g', rho);
    lines{end+1} = '';
    
    lines{end+1} = '--- STRESS-CHARGE FORM (cE, e, epsS) ---';
    lines{end+1} = 'Elasticity matrix, Voigt notation (cE) [Pa] (6x6):';
    for r = 1:6
        lines{end+1} = sprintf('%.6E\t%.6E\t%.6E\t%.6E\t%.6E\t%.6E', cE(r, :));
    end
    lines{end+1} = '';
    
    lines{end+1} = 'Coupling matrix, Voigt notation (e) [C/m^2] (3x6):';
    for r = 1:3
        lines{end+1} = sprintf('%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f', e(r, :));
    end
    lines{end+1} = '';
    
    lines{end+1} = 'Relative permittivity (epsS / eps0) [1] (3x3):';
    for r = 1:3
        lines{end+1} = sprintf('%.2f\t%.2f\t%.2f', epsS_rel(r, :));
    end
    lines{end+1} = '';

    lines{end+1} = '--- STRAIN-CHARGE FORM (sE, d, epsT) ---';
    lines{end+1} = 'Compliance matrix, Voigt notation (sE) [1/Pa] (6x6):';
    for r = 1:6
        lines{end+1} = sprintf('%.6E\t%.6E\t%.6E\t%.6E\t%.6E\t%.6E', sE(r, :));
    end
    lines{end+1} = '';
    
    lines{end+1} = 'Coupling matrix, Voigt notation (d) [C/N] (3x6):';
    for r = 1:3
        lines{end+1} = sprintf('%.6E\t%.6E\t%.6E\t%.6E\t%.6E\t%.6E', d(r, :));
    end
    lines{end+1} = '';
    
    lines{end+1} = 'Relative permittivity (epsT / eps0) [1] (3x3):';
    for r = 1:3
        lines{end+1} = sprintf('%.2f\t%.2f\t%.2f', epsT_rel(r, :));
    end

    out_text = strjoin(lines, newline);
    fprintf('%s\n', out_text);

    if ~isempty(output_file)
        fid = fopen(output_file, 'w');
        fprintf(fid, '%s\n', out_text);
        fclose(fid);
        fprintf('\n[OK] Данные для COMSOL сохранены в файл: %s\n', output_file);
    end
end

function val = get_num(row, col_name, is_required)
    if ~ismember(col_name, row.Properties.VariableNames)
        if is_required
            error('В таблице отсутствует обязательный столбец "%s".', col_name);
        else
            val = NaN;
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
    if is_required && (isempty(val) || isnan(val))
        error('Некорректное или пустое значение в столбце "%s".', col_name);
    end
end
