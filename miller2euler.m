function euler_angles = miller2euler(hkl, uvw, c_over_a)
% MILLER2EULER Переводит индексы Миллера (hkl) или Миллера-Браве (hkil)
% в углы Эйлера [ang1, ang2, ang3] в градусах по стандарту Z-X-Z (IEEE Std 176).
%
% Синтаксис:
%   euler_angles = miller2euler(hkl)
%   euler_angles = miller2euler(hkl, uvw)
%   euler_angles = miller2euler(hkil, uvtw, c_over_a)
%
% Входные параметры:
%   hkl      - Вектор из 3 чисел [h, k, l] (кубическая решетка)
%              или из 4 чисел [h, k, i, l] (гексагональная/тригональная, i = -(h+k)).
%   uvw      - Вектор направления в плоскости среза (3 или 4 числа). Необязательно.
%   c_over_a - Отношение параметров решетки c/a (обязательно только если l ~= 0 или w ~= 0
%              в 4-индексной записи). Примеры: Quartz = 1.100, LiNbO3 = 2.687, AlN = 1.600.

    if nargin < 2, uvw = []; end
    if nargin < 3, c_over_a = []; end

    % 1. ПЕРЕВОД ПЛОСКОСТИ СРЕЗА (hkl / hkil) В ДЕКАРТОВУ НОРМАЛЬ Z'
    if numel(hkl) == 3
        n_cart = reshape(hkl, 1, 3);
    elseif numel(hkl) == 4
        h = hkl(1); k = hkl(2); i = hkl(3); l = hkl(4);
        if abs((h + k) + i) > 1e-5
            error('Ошибка в индексах Миллера-Браве (hkil): должно выполняться i = -(h + k).');
        end
        if l ~= 0 && isempty(c_over_a)
            error('Для наклонных срезов (l ~= 0) в 4-индексной записи укажите третий аргумент: отношение c/a.');
        end
        if isempty(c_over_a), c_over_a = 1; end
        
        % Переход в декартову систему IEEE (X || a1, Z || c)
        n_cart = [h, (h + 2*k)/sqrt(3), l / c_over_a];
    else
        error('Плоскость среза должна задаваться вектором из 3 или 4 чисел.');
    end

    if norm(n_cart) < 1e-12
        error('Индексы плоскости не могут быть нулевыми.');
    end
    z_new = n_cart / norm(n_cart);

    % 2. ПЕРЕВОД НАПРАВЛЕНИЯ (uvw / uvtw) В ДЕКАРТОВ ВЕКТОР X'
    if isempty(uvw)
        % Автовыбор направления X' в плоскости среза
        if abs(z_new(1)) < 0.99
            ref = eye(1, 3);
        else
            ref = circshift(eye(1, 3), 1);
        end
        x_new = cross(ref, z_new);
        x_new = x_new / norm(x_new);
    else
        if numel(uvw) == 3
            d_cart = reshape(uvw, 1, 3);
        elseif numel(uvw) == 4
            u = uvw(1); v = uvw(2); t = uvw(3); w = uvw(4);
            if abs((u + v) + t) > 1e-5
                error('Ошибка в индексах направления [uvtw]: должно выполняться t = -(u + v).');
            end
            if w ~= 0 && isempty(c_over_a)
                error('Для направлений с w ~= 0 в 4-индексной записи укажите отношение c/a.');
            end
            if isempty(c_over_a), c_over_a = 1; end
            
            d_cart = [1.5*u, (sqrt(3)/2)*(u + 2*v), w * c_over_a];
        else
            error('Направление должно задаваться вектором из 3 или 4 чисел.');
        end

        % Проверка ортогональности направления и нормали к плоскости
        if abs(dot(n_cart, d_cart)) > 1e-5
            error('Указанное направление не лежит в плоскости среза (скалярное произведение ~= 0).');
        end
        x_new = d_cart / norm(d_cart);
    end

    % 3. ДОПОЛНЕНИЕ ДО ПРАВОЙ ТРОЙКИ ОСЕЙ Y'
    y_new = cross(z_new, x_new);
    R = [x_new; y_new; z_new];

    % 4. ИЗВЛЕЧЕНИЕ УГЛОВ ЭЙЛЕРА Z-X-Z (IEEE Std 176)
    cos_ang2 = max(-1, min(1, R(3,3)));
    ang2 = acosd(cos_ang2);

    if abs(sind(ang2)) > 1e-7
        ang1 = atan2d(R(3,1), -R(3,2));
        ang3 = atan2d(R(1,3),  R(2,3));
    else
        ang1 = atan2d(R(1,2), R(1,1));
        ang3 = 0;
    end

    euler_angles = [ang1, ang2, ang3];
    euler_angles(abs(euler_angles) < 1e-10) = 0;

    fprintf('Углы Эйлера (Z-X-Z): [%.4f, %.4f, %.4f] град.\n', ...
            euler_angles(1), euler_angles(2), euler_angles(3));
end
