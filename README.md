# Montador de Horários

Programa para montar o horário escolar automaticamente. Você cadastra professores, disciplinas, turmas, quantidade de aulas e os horários em que cada professor pode lecionar, e o programa calcula a distribuição das aulas:

- nenhum professor fica em duas turmas ao mesmo tempo, inclusive entre segmentos cujos horários se cruzam (por exemplo, Fundamental e Médio);
- nenhuma aula cai em horário que o professor bloqueou;
- disciplinas com 2 ou mais aulas ficam em aulas duplas sempre que possível; quando a dupla causaria conflito, a aula fica sozinha;
- vários turnos (manhã, tarde, noite), cada um com seus segmentos, turmas e horários do sinal;
- ajustes manuais (trocar duas aulas, fixar uma aula no lugar) e geração de novo respeitando o que foi fixado;
- exportação para Word, no formato do quadro de horários da escola (um quadro por turno, cores por professor), e para Excel.

## Estrutura

| Caminho | O que é |
|---|---|
| `horarios.html` | O programa inteiro: telas, algoritmo de montagem (entre `/*SOLVER-START*/` e `/*SOLVER-END*/`), exportação para Word e Excel. Funciona também como página web. |
| `mac-app/Sources/main.swift` | App do Mac: janela com a página, gravação dos dados em disco, janelas de salvar/abrir arquivo, menus. |
| `mac-app/Sources/icone.swift` | Desenha o ícone do app. |
| `mac-app/Resources/ponte.js` | Liga a página ao app do Mac (dados e downloads). |
| `mac-app/Resources/xlsx.full.min.js`, `jszip.min.js` | Bibliotecas para gerar Excel e Word sem internet (SheetJS 0.18.5 e JSZip 3.10.1). |
| `mac-app/Resources/estado-inicial.json` | Dados de exemplo usados na primeira vez que o app abre. |
| `mac-app/build.sh` | Gera o `Montador de Horários.app`. |

## Gerar o app do Mac

Precisa do Xcode (ou das Command Line Tools) instalado.

```bash
cd mac-app
./build.sh
```

O app sai em `mac-app/Montador de Horários.app` e roda em Macs com chip Apple e Intel, a partir do macOS 12. Para instalar, copie para a pasta Aplicativos.

### Modelo do Word da escola

Para o Word sair no formato da escola, coloque o modelo em `mac-app/Resources/modelo-word.docx` antes de rodar o `build.sh`. Esse arquivo não fica no repositório, porque contém nomes de pessoas e o logotipo da escola. Sem ele, o Word sai num formato simples. Também dá para escolher outro modelo pelo próprio programa, em **Horários do sinal e regras → Documento do Word**.

## Onde ficam os dados

No app do Mac, em `~/Library/Application Support/Montador de Horarios/`. A cada salvamento o app guarda também a versão anterior (`escola-estado.anterior.json`). Os dados não ficam no repositório.
