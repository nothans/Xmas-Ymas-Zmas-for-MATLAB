function name = directionName(d)
%DIRECTIONNAME Name a tree by the direction it points: "Xmas Tree", "Ymas Tree", ...
%   name = directionName(d) takes a direction vector d (any nonzero length).
%   Along a coordinate axis the name is the axis letter: [1 0 0] gives
%   "Xmas Tree" and [0 0 -1] gives "−Zmas Tree". Any other direction names
%   its unit vector, rounded to two decimals:
%
%       directionName([1 1 0])    % "(0.71x + 0.71y)mas Tree"
%       directionName([1 -2 2])   % "(0.33x − 0.67y + 0.67z)mas Tree"

arguments
    d (1,3) double {mustBeFinite, mustBeReal}
end

n = norm(d);
if n < eps
    error("zmas:zeroDirection", "Direction must be nonzero.");
end
u = d/n;
minus = char(8722);
letters = 'xyz';

[big, i] = max(abs(u));
if big > 1 - 5e-5
    sign = '';
    if u(i) < 0
        sign = minus;
    end
    name = string(sign) + upper(letters(i)) + "mas Tree";
    return
end

c = round(u, 2);
terms = strings(0);
for k = 1:3
    if c(k) == 0
        continue
    end
    mag = sprintf('%.2f%s', abs(c(k)), letters(k));
    if isempty(terms)
        if c(k) < 0
            mag = [minus mag]; %#ok<AGROW>
        end
        terms(end+1) = mag; %#ok<AGROW>
    elseif c(k) < 0
        terms(end+1) = [minus ' ' mag]; %#ok<AGROW>
    else
        terms(end+1) = ['+ ' mag]; %#ok<AGROW>
    end
end
name = "(" + strjoin(terms, " ") + ")mas Tree";
end
