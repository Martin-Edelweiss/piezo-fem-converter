function [apdl_code, matrices] = piezo2ansys(excel_file, sheet_name, mat_name, pol_axis, mat_id, output_file)
% PIEZO2ANSYS Конвертирует константы пьезоматериала из Excel в макрос ANSYS APDL.
%
% Синтаксис:
%   [apdl_code, matrices] = piezo2ansys(excel_file, sheet_name, mat_name, pol_axis, mat_id, output_file)
%
% Описание:
%   Функция считывает исходные упругие податливости (s^E), пьезомодули (d) и 
%   диэлектрическую проницаемость свободного кристалла (eps^T) из таблицы Excel, 
%   пересчитывает их в матрицы жесткости (c^E), пьезоконстант (e) и проницаемости 
%   зажатого кристалла (eps^S) с учетом перестановки сдвиговых осей ANSYS 
%   (xy, yz, xz) и формирует готовый скрипт APDL.
%
% Входные параметры:
%   excel_file  - Имя или полный путь к Excel-файлу базы данных (строка).
%   sheet_name  - Номер листа (например, 1) или его точное название (например, 'Лист1').
%                 По умолчанию: 1.
%   mat_name    - Название материала из столбца 'Material' (например, 'PZT-5H').
%   pol_axis    - Ось поляризации материала: 'Z', 'Y' или 'X' (по умолчанию: 'Z').
%   mat_id      - Номер материала (ID) в проекте ANSYS (по умолчанию: 1).
%   output_file - Имя выходного файла для сохранения макроса, например 'pzt5h.mac'.
%                 Если не указано или пусто (''), файл на диске не создается.
%
% Выходные параметры:
%   apdl_code   - Сформированный текст макроса ANSYS APDL (строка).
%   matrices    - Структура с рассчитанными матрицами (cE, e, epsS, epsS_rel, sE, dT, epsT, rho).
%
% Примеры использования:
%   % 1. Полный вызов с сохранением макроса в файл (ось Z, ID материала = 1):
%   piezo2ansys('My_Piezo_DB.xlsx', 1, 'PZT-5H', 'Z', 1, 'pzt5h.mac');
%
%   % 2. Быстрый вывод в командное окно без сохранения в файл (по умолчанию ось Z, ID = 1):
%   piezo2ansys('My_Piezo_DB.xlsx', 1, 'Pz26');
%
%   % 3. Получение рассчитанных матриц в рабочую область MATLAB для расчетов:
%   [code, mats] = piezo2ansys('My_Piezo_DB.xlsx', 'Лист1', 'CTS-19', 'X', 2, 'cts19_x.mac');
%
% См. также: READTABLE, DETECTIMPORTOPTIONS, SHEETNAMES.

    if nargin < 2 || isempty(sheet_name), sheet_name = 1; end
    if nargin < 4 || isempty(pol_axis), pol_axis = 'Z'; end
    if nargin < 5 || isempty(mat_id), mat_id = 1; end
    if nargin < 6, output_file = ''; end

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

    % Поиск нужной строки по названию материала
    idx = find(strcmpi(strtrim(string(T.Material)), strtrim(string(mat_name))), 1);
    if isempty(idx)
        error('Материал "%s" не найден в столбце Material.', mat_name);
    end

    row = T(idx, :);
    eps0 = 8.8541878e-12;

    % Безопасное извлечение чисел (работает с точками, запятыми и текстом)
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

    % Авторасчет s66, если столбец отсутствует, пуст или содержит NaN
    s66 = get_num(row, 's66', false);
    if isnan(s66)
        s66 = 2 * (s11 - s12);
    end

    % 2. СБОРКА МАТРИЦ В НОТАЦИИ ANSYS (сдвиги: xy, yz, xz)
    sE = zeros(6, 6);
    dT = zeros(6, 3);
    
    switch upper(strtrim(pol_axis))
        case 'Z'
            sE(1:3, 1:3) = [s11, s12, s13; s12, s11, s13; s13, s13, s33];
            sE(4,4) = s66; sE(5,5) = s44; sE(6,6) = s44;
            dT(1,3) = d31; dT(2,3) = d31; dT(3,3) = d33;
            dT(5,2) = d15; dT(6,1) = d15;
            epsT = diag([eps11_T_rel, eps11_T_rel, eps33_T_rel]) * eps0;
        case 'Y'
            sE(1:3, 1:3) = [s11, s13, s12; s13, s33, s13; s12, s13, s11];
            sE(4,4) = s44; sE(5,5) = s44; sE(6,6) = s66;
            dT(1,2) = d31; dT(2,2) = d33; dT(3,2) = d31;
            dT(4,1) = d15; dT(5,3) = d15;
            epsT = diag([eps11_T_rel, eps33_T_rel, eps11_T_rel]) * eps0;
        case 'X'
            sE(1:3, 1:3) = [s33, s13, s13; s13, s11, s12; s13, s12, s11];
            sE(4,4) = s44; sE(5,5) = s66; sE(6,6) = s44;
            dT(1,1) = d33; dT(2,1) = d31; dT(3,1) = d31;
            dT(4,2) = d15; dT(6,3) = d15;
            epsT = diag([eps33_T_rel, eps11_T_rel, eps11_T_rel]) * eps0;
        otherwise
            error('Ось поляризации должна быть Z, Y или X.');
    end

    % 3. МАТРИЧНЫЙ ПЕРЕСЧЕТ
    cE       = inv(sE);
    e        = cE * dT;
    epsS     = epsT - (dT') * e;
    epsS_rel = diag(epsS) / eps0;

    matrices = struct('sE', sE, 'cE', cE, 'dT', dT, 'e', e, 'epsT', epsT, 'epsS', epsS, 'epsS_rel', epsS_rel, 'rho', rho);

    % 4. ФОРМИРОВАНИЕ КОДА APDL
    lines = {
        sprintf('/com  %s    %s-polarized', mat_name, upper(pol_axis)), '', ...
        '/com  Stiffness', ...
        sprintf('TB,   ANEL,   %d,     1,     0', mat_id), ...
        sprintf('TBDATA,  1,  %.4E, %.4E, %.4E', cE(1,1), cE(1,2), cE(1,3)), ...
        sprintf('TBDATA,  7,  %.4E, %.4E',       cE(2,2), cE(2,3)), ...
        sprintf('TBDATA, 12,  %.4E',             cE(3,3)), ...
        sprintf('TBDATA, 16,  %.4E',             cE(4,4)), ...
        sprintf('TBDATA, 19,  %.4E',             cE(5,5)), ...
        sprintf('TBDATA, 21,  %.4E',             cE(6,6)), '', ...
        '/com  Piezo matrix', ...
        sprintf('TB,   PIEZ,   %d', mat_id)
    };
    
    e_vec = reshape(e', [], 1);
    for k = 1:length(e_vec)
        if abs(e_vec(k)) > 1e-9
            lines{end+1} = sprintf('TBDATA, %2d,  %.4f', k, e_vec(k));
        end
    end
    
    lines = [lines, {
        '', '/com  Permittivity', ...
        sprintf('EMUNIT, EPZRO, %.2E', eps0), ...
        sprintf('MP,   PERX,   %d,   %.0f', mat_id, epsS_rel(1)), ...
        sprintf('MP,   PERY,   %d,   %.0f', mat_id, epsS_rel(2)), ...
        sprintf('MP,   PERZ,   %d,   %.0f', mat_id, epsS_rel(3)), '', ...
        '/com  Density', ...
        sprintf('MP,   DENS,   %d,   %g', mat_id, rho)
    }];

    apdl_code = strjoin(lines, newline);
    fprintf('%s\n', apdl_code);

    if ~isempty(output_file)
        fid = fopen(output_file, 'w');
        fprintf(fid, '%s\n', apdl_code);
        fclose(fid);
        fprintf('\n[OK] Макрос сохранен в файл: %s\n', output_file);
    end
end

%% Вспомогательная функция для безопасного чтения чисел из ячеек любого типа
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
    if iscell(raw_val)
        raw_val = raw_val{1};
    end
    
    if isnumeric(raw_val)
        val = double(raw_val);
    elseif ischar(raw_val) || isstring(raw_val)
        % Замена русской запятой на точку и перевод строки в число
        clean_str = strrep(strtrim(string(raw_val)), ',', '.');
        val = str2double(clean_str);
    else
        val = NaN;
    end
    
    if is_required && (isempty(val) || isnan(val))
        error('Некорректное или пустое значение в столбце "%s".', col_name);
    end
end
