clear; close all; clc

% Leitura da imagem
img = imread(fullfile('exemplos', 'teste03.png'));

% Parâmetros
tolerancia = 90;                  % Range de cor desejado
nova_cor = [255, 0, 0];           % Cor do esqueleto
ativar_binarizacao = true;        % Ativa ou desativa binarização
identificar_direcao = true;         % true: identifica normalmente a direcao principal da trinca
                                    % false: ignora a identificacao e considera SEMPRE direcao horizontal
cor_fundo = [0, 0, 0];            % Cor de fundo da imagem binarizada

% Seleção da cor alvo

% figure;
% imshow(img);
% title('Clique em um ponto da trinca para selecionar a cor alvo');
% [x, y] = ginput(1);
% largura = round(x);
% altura = round(y);
% cor_alvo = squeeze(img(altura, largura, :))';

cor_alvo = [0, 0, 200];

%% Criação da máscara da trinca (por cor alvo)
img_double = double(img);
diffs = abs(img_double - reshape(double(cor_alvo), 1, 1, 3));
mask = all(diffs <= tolerancia, 3);

%% Contagem de pixels da cor alvo (pixels pertencentes à trinca)
num_pixels_trinca = sum(mask(:));
fprintf('Número total de pixels da cor alvo (trinca): %d\n', num_pixels_trinca);

%% Criar máscara do material (área não branca)
limiar_fundo = 250;
mascara_material = any(img < limiar_fundo, 3);

%% Cálculo da maior linha horizontal do material (considerando furos)
max_segmento = 0;
linha_segmento = 0;
for l = 1:size(mascara_material,1)
    linha = mascara_material(l,:);
    cols = find(linha);
    if ~isempty(cols)
        comprimento_total = max(cols) - min(cols) + 1;
        if comprimento_total > max_segmento
            max_segmento = comprimento_total;
            linha_segmento = l;
        end
    end
end
fprintf('Maior linha horizontal do material: %d pixels (linha %d)\n', max_segmento, linha_segmento);

% INPUT: valor real dessa linha em metros
comprimento_real_m = 1;

% Escala pixel -> metro
tamanho_pixel_m = comprimento_real_m / max_segmento;
fprintf('Escala: 1 pixel = %.6f m\n', tamanho_pixel_m);

%% Verificação de existência de trinca
if ~any(mask(:))
    fprintf('\nNenhum pixel com a cor alvo foi encontrado.\n');
    comprimento_total_px = 0;
    comprimento_total_m  = 0;

    fprintf('\nComprimento total de todas as trincas: %.2f px (%.6f m)\n', ...
    comprimento_total_px, comprimento_total_m);

    return;
end

%% Detecta trincas conectadas
cc = bwconncomp(mask); % Computa grupos de pixels conectados
img_esqueleto = img;

% Inicializa máscara final de posições do esqueleto (consolidada)
mask_esqueleto_pos = false(size(mask));
trincas_esqueleto = cell(cc.NumObjects, 1);
estatisticas_trincas = struct();

for i = 1:cc.NumObjects
    componente_mask = false(size(mask));
    componente_mask(cc.PixelIdxList{i}) = true;

    mask_trinca_atual = false(size(mask));

    [linhas, colunas] = ind2sub(size(mask), cc.PixelIdxList{i});
    dispersao_x = range(colunas);
    dispersao_y = range(linhas);
    if identificar_direcao
        trinca_vertical = dispersao_y > dispersao_x;
    else
        trinca_vertical = false; % forca direcao horizontal
    end

    lin_min = min(linhas); lin_max = max(linhas);
    col_min = min(colunas); col_max = max(colunas);
    sub_img = img(lin_min:lin_max, col_min:col_max, :);
    sub_mask = componente_mask(lin_min:lin_max, col_min:col_max);

    if trinca_vertical
        sub_img = permute(sub_img, [2, 1, 3]);
        sub_mask = sub_mask';
    end

    [alt_sub, larg_sub, ~] = size(sub_img);

    for col = 1:larg_sub
        linhas_cor = find(sub_mask(:, col));
        if ~isempty(linhas_cor)
            difs = diff(linhas_cor);
            indices_de_quebra = find(difs > 1);
            segmentos = {};
            inicio = 1;
            for k = 1:length(indices_de_quebra)
                fim = indices_de_quebra(k);
                segmentos{end+1} = linhas_cor(inicio:fim);
                inicio = fim + 1;
            end
            segmentos{end+1} = linhas_cor(inicio:end);

            for s = 1:length(segmentos)
                segmento = segmentos{s};
                idx_meio = round(length(segmento)/2);
                lin_meio = segmento(idx_meio);

                sub_img(lin_meio, col, :) = reshape(nova_cor, 1, 1, 3);

                if trinca_vertical
                    row_global = lin_min + col - 1;
                    col_global = col_min + lin_meio - 1;
                else
                    row_global = lin_min + lin_meio - 1;
                    col_global = col_min + col - 1;
                end

                mask_trinca_atual(row_global, col_global) = true;
                mask_esqueleto_pos(row_global, col_global) = true;
            end
        end
    end

    if trinca_vertical
        sub_img = permute(sub_img, [2, 1, 3]);
    end

    img_esqueleto(lin_min:lin_max, col_min:col_max, :) = ...
        max(img_esqueleto(lin_min:lin_max, col_min:col_max, :), sub_img);

    % === Estatísticas em pixels (tratamento de divergências corrigido) ===
    [linhas_trinca, colunas_trinca] = find(mask_trinca_atual);

    % Guarda os pixels como pares (linha, coluna)
    trinca_pixels = [linhas_trinca, colunas_trinca];

    % Decide orientação predominante
    dispersao_x = range(colunas_trinca);
    dispersao_y = range(linhas_trinca);
    if identificar_direcao
        trinca_vertical = dispersao_y > dispersao_x;
    else
        trinca_vertical = false; % forca direcao horizontal
    end

    comprimento_total_px = 0;
    ramos = {}; % opcional: armazena sequências de pixels por ramo

    if trinca_vertical
        % --- tratar como vertical: eixo principal = linha (y) cresce ---
        % construir map de linhas -> cols presentes
        linhas_unicas = unique(trinca_pixels(:,1));
        % cria cell com colunas presentes em cada linha
        row_cols = cell(length(linhas_unicas),1);
        for idx = 1:length(linhas_unicas)
            r = linhas_unicas(idx);
            row_cols{idx} = sort(trinca_pixels(trinca_pixels(:,1)==r,2));
        end

        % percorre linhas na ordem (top -> bottom)
        idx = 1;
        while idx <= length(linhas_unicas)
            cols_here = row_cols{idx};
            count_here = length(cols_here);

            % se próximo existe
            if idx < length(linhas_unicas)
                cols_next = row_cols{idx+1};
                count_next = length(cols_next);
            else
                cols_next = [];
                count_next = 0;
            end

            if count_here == 1 && count_next > 1
                % pivô detectado (linha pivot = linhas_unicas(idx))
                pivot_row = linhas_unicas(idx);
                pivot_col = cols_here(1);

                % identifica o segmento divergente (desde idx+1 até o fim da divergência)
                div_start = idx+1;
                div_end = div_start;
                while div_end <= length(linhas_unicas) && length(row_cols{div_end}) > 1
                    div_end = div_end + 1;
                end
                % div_end é 1 a mais se encontrou convergência; conv_idx = div_end if convergiu, ou div_end>length => sem convergência
                convergiu = (div_end <= length(linhas_unicas)) && (length(row_cols{div_end}) == 1);

                % primeiro percorre ramo com maior coordenada de coluna (ramo "direita" -> maior coluna)
                prev_col = pivot_col;
                prev_row = pivot_row;
                ramo_pixels = [prev_row, prev_col];
                for j = div_start:(div_end-1)
                    cols_j = row_cols{j};
                    target_col = max(cols_j); % escolha: maior coluna (analogia ao 'maior coordenada vertical' no caso horizontal)
                    % distância
                    dx = target_col - prev_col;
                    dy = linhas_unicas(j) - prev_row; % linha atual - prev_row
                    comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                    prev_col = target_col;
                    prev_row = linhas_unicas(j);
                    ramo_pixels(end+1,:) = [prev_row, prev_col];
                end
                % se convergiu, adicionar distância até pixel de convergência
                if convergiu
                    conv_row = linhas_unicas(div_end);
                    conv_col = row_cols{div_end}(1); % único
                    dx = conv_col - prev_col;
                    dy = conv_row - prev_row;
                    comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                    ramo_pixels(end+1,:) = [conv_row, conv_col];
                end
                ramos{end+1} = ramo_pixels;

                % agora percorre o ramo com menor coluna (ramo "esquerda")
                prev_col = pivot_col;
                prev_row = pivot_row;
                ramo_pixels = [prev_row, prev_col];
                for j = div_start:(div_end-1)
                    cols_j = row_cols{j};
                    target_col = min(cols_j); % menor coluna
                    dx = target_col - prev_col;
                    dy = linhas_unicas(j) - prev_row;
                    comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                    prev_col = target_col;
                    prev_row = linhas_unicas(j);
                    ramo_pixels(end+1,:) = [prev_row, prev_col];
                end
                if convergiu
                    conv_row = linhas_unicas(div_end);
                    conv_col = row_cols{div_end}(1);
                    dx = conv_col - prev_col;
                    dy = conv_row - prev_row;
                    comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                    ramo_pixels(end+1,:) = [conv_row, conv_col];
                end
                ramos{end+1} = ramo_pixels;

                % avança o índice: se convergiu pula até div_end, senão pula até div_end (fim do vetor)
                if convergiu
                    idx = div_end + 1;
                else
                    idx = div_end;
                end
            else
                % caso normal: move um passo simples entre pixels adjacentes na direção principal
                % se houver >1 pixel nessa linha mas não é pivô, pegamos o pixel que "faz sentido"
                % abordagem simples: se única posição, não soma nada aqui; se houver transição para próxima linha, soma a distância
                if idx < length(linhas_unicas)
                    % escolher correspondência entre colunas: se ambos tiverem 1 pixel, soma direta
                    if length(cols_here)==1 && length(cols_next)==1
                        dx = cols_next(1) - cols_here(1);
                        dy = linhas_unicas(idx+1) - linhas_unicas(idx);
                        comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                        ramos{end+1} = [linhas_unicas(idx), cols_here(1); linhas_unicas(idx+1), cols_next(1)];
                    else
                        % Não é pivô e há >1 pixel, para simplicidade conecte o pixel mais próximo por coluna/linha
                        % Encontrar par mais próximo entre cols_here e cols_next:
                        best_pair = [cols_here(1), cols_next(1)];
                        best_dist = inf;
                        for a = 1:length(cols_here)
                            for b = 1:length(cols_next)
                                dx = cols_next(b) - cols_here(a);
                                dy = linhas_unicas(idx+1) - linhas_unicas(idx);
                                d = sqrt(dx^2 + dy^2);
                                if d < best_dist
                                    best_dist = d;
                                    best_pair = [cols_here(a), cols_next(b)];
                                end
                            end
                        end
                        comprimento_total_px = comprimento_total_px + best_dist;
                        ramos{end+1} = [linhas_unicas(idx), best_pair(1); linhas_unicas(idx+1), best_pair(2)];
                    end
                end
                idx = idx + 1;
            end
        end

    else
        % --- tratar como horizontal: eixo principal = coluna (x) cresce ---
        cols_unicas = unique(trinca_pixels(:,2));
        % cria cell com linhas presentes em cada coluna
        col_rows = cell(length(cols_unicas),1);
        for idx = 1:length(cols_unicas)
            c = cols_unicas(idx);
            col_rows{idx} = sort(trinca_pixels(trinca_pixels(:,2)==c,1));
        end

        % percorre colunas na ordem (esquerda -> direita)
        idx = 1;
        while idx <= length(cols_unicas)
            rows_here = col_rows{idx};
            count_here = length(rows_here);

            if idx < length(cols_unicas)
                rows_next = col_rows{idx+1};
                count_next = length(rows_next);
            else
                rows_next = [];
                count_next = 0;
            end

            if count_here == 1 && count_next > 1
                % pivô detectado (col pivot = cols_unicas(idx))
                pivot_col = cols_unicas(idx);
                pivot_row = rows_here(1);

                % identifica o segmento divergente (desde idx+1 até o fim da divergência)
                div_start = idx+1;
                div_end = div_start;
                while div_end <= length(cols_unicas) && length(col_rows{div_end}) > 1
                    div_end = div_end + 1;
                end
                convergiu = (div_end <= length(cols_unicas)) && (length(col_rows{div_end}) == 1);

                % primeiro percorre ramo inferior (maior coordenada vertical -> maior row)
                prev_col = pivot_col;
                prev_row = pivot_row;
                ramo_pixels = [prev_row, prev_col];
                for j = div_start:(div_end-1)
                    rows_j = col_rows{j};
                    target_row = max(rows_j); % maior coordenada vertical (row)
                    dx = cols_unicas(j) - prev_col;
                    dy = target_row - prev_row;
                    comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                    prev_col = cols_unicas(j);
                    prev_row = target_row;
                    ramo_pixels(end+1,:) = [prev_row, prev_col];
                end
                if convergiu
                    conv_col = cols_unicas(div_end);
                    conv_row = col_rows{div_end}(1); % único
                    dx = conv_col - prev_col;
                    dy = conv_row - prev_row;
                    comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                    ramo_pixels(end+1,:) = [conv_row, conv_col];
                end
                ramos{end+1} = ramo_pixels;

                % agora percorre ramo superior (menor coordenada vertical -> menor row)
                prev_col = pivot_col;
                prev_row = pivot_row;
                ramo_pixels = [prev_row, prev_col];
                for j = div_start:(div_end-1)
                    rows_j = col_rows{j};
                    target_row = min(rows_j); % menor coordenada vertical (row)
                    dx = cols_unicas(j) - prev_col;
                    dy = target_row - prev_row;
                    comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                    prev_col = cols_unicas(j);
                    prev_row = target_row;
                    ramo_pixels(end+1,:) = [prev_row, prev_col];
                end
                if convergiu
                    conv_col = cols_unicas(div_end);
                    conv_row = col_rows{div_end}(1);
                    dx = conv_col - prev_col;
                    dy = conv_row - prev_row;
                    comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                    ramo_pixels(end+1,:) = [conv_row, conv_col];
                end
                ramos{end+1} = ramo_pixels;

                % avança o índice
                if convergiu
                    idx = div_end + 1;
                else
                    idx = div_end;
                end
            else
                % caso normal: transição simples para próxima coluna
                if idx < length(cols_unicas)
                    % escolher correspondência entre rows_here e rows_next
                    if length(rows_here)==1 && length(rows_next)==1
                        dx = cols_unicas(idx+1) - cols_unicas(idx);
                        dy = rows_next(1) - rows_here(1);
                        comprimento_total_px = comprimento_total_px + sqrt(dx^2 + dy^2);
                        ramos{end+1} = [rows_here(1), cols_unicas(idx); rows_next(1), cols_unicas(idx+1)];
                    else
                        % não-pivô com múltiplos pixels - pareie os pixels mais próximos
                        best_dist = inf;
                        for a = 1:length(rows_here)
                            for b = 1:length(rows_next)
                                dx = cols_unicas(idx+1) - cols_unicas(idx);
                                dy = rows_next(b) - rows_here(a);
                                d = sqrt(dx^2 + dy^2);
                                if d < best_dist
                                    best_dist = d;
                                    best_pair = [rows_here(a), rows_next(b)];
                                end
                            end
                        end
                        comprimento_total_px = comprimento_total_px + best_dist;
                        ramos{end+1} = [best_pair(1), cols_unicas(idx); best_pair(2), cols_unicas(idx+1)];
                    end
                end
                idx = idx + 1;
            end
        end
    end

    comprimento_total_m  = comprimento_total_px * tamanho_pixel_m;

    estatisticas_trincas(i).pixels = trinca_pixels;
    estatisticas_trincas(i).ramos = ramos;
    estatisticas_trincas(i).comprimento_px = comprimento_total_px;
    estatisticas_trincas(i).comprimento_m  = comprimento_total_m;
    estatisticas_trincas(i).orientacao = ifelse(trinca_vertical, 'Vertical', 'Horizontal');
    estatisticas_trincas(i).bbox = [lin_min, lin_max, col_min, col_max];

end

%% BINARIZAÇÃO
if ativar_binarizacao
    img_binarizada = img;
    for ch = 1:3
        canal = img_binarizada(:, :, ch);
        canal(mascara_material & ~mask_esqueleto_pos) = cor_fundo(ch);
        canal(mask_esqueleto_pos) = nova_cor(ch);
        img_binarizada(:, :, ch) = canal;
    end
end

%% EXIBIÇÃO
figure; imshow(img); title('Imagem original'); impixelinfo;
% figure; imshow(img_esqueleto); title('Imagem com esqueleto'); impixelinfo;
figure; imshow(img_binarizada); title('Imagem binarizada'); impixelinfo;

fprintf('\n=== Estatísticas das trincas ===\n');
for i = 1:cc.NumObjects
    fprintf('Trinca %d: %.2f px (%.6f m), %s\n', ...
        i, estatisticas_trincas(i).comprimento_px, ...
        estatisticas_trincas(i).comprimento_m, ...
        estatisticas_trincas(i).orientacao);
end

% Comprimento total geral
comprimento_total_px = sum([estatisticas_trincas.comprimento_px])+1;
comprimento_total_m  = sum([estatisticas_trincas.comprimento_m])+(tamanho_pixel_m);

fprintf('\nComprimento total de todas as trincas: %.2f px (%.6f m)\n', ...
    comprimento_total_px, comprimento_total_m);

area = num_pixels_trinca*(tamanho_pixel_m^2);
fprintf('Área total de trinca: %.6f m^2\n',area);

%% Função auxiliar
function resultado = ifelse(condicao, valor_true, valor_false)
    if condicao
        resultado = valor_true;
    else
        resultado = valor_false;
    end
end
