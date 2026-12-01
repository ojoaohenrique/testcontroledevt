# GML — Sistema Operacional

Sistema operacional da **Guarda Municipal de Laguna (GML)**: controle de viaturas, abastecimentos, ordens de serviço, relatórios diários e A.R.V.C, em um aplicativo web que funciona no computador e no celular (PWA).

> Software proprietário — todos os direitos reservados. Veja [LICENSE](LICENSE).

---

## Módulos

| Módulo | Página | O que faz |
|--------|--------|-----------|
| **Dashboard** | `dashboard.html` | Indicadores do dia (viaturas em serviço, saídas, km rodado, abastecimentos, O.S. em andamento, relatórios) e gráficos. Atualiza sozinho a cada 60 s. |
| **Viaturas** | `viaturas.html` | Saída e chegada de viaturas (motorista, patrulheiro, inspetor, km, fotos, observações) e abastecimentos com média km/l. |
| **Relatório Diário** | `relatorio-diario.html` | Registro das atividades do turno: equipe, bairros, ocorrências, autos de infração, atividades por O.S., situação da viatura, combustível, fotos, PDF e envio por WhatsApp. |
| **Ordens de Serviço** | `ordens-servico.html` | Abertura e acompanhamento de O.S. com prioridade e status, PDF e geração do Relatório Diário a partir da O.S. concluída. |
| **A.R.V.C** | `boletim-ocorrencia.html` | Auto de Recolhimento de Veículo com numeração automática por ano, dados do veículo, proprietário e condutor, fotos, PDF e Word. |

### Regras do Relatório Diário

- Todos os usuários autorizados **veem** todos os relatórios.
- Só **quem criou** pode **editar**, e por até **26 horas** depois de criar. Depois disso o relatório fica **fechado**.
- Só **quem criou** pode **excluir**.
- As regras são aplicadas no banco de dados (não dá para burlar pela tela).

---

## Tecnologias

- **Frontend:** HTML, CSS e JavaScript puro (sem framework), PWA com service worker
- **Banco, login e arquivos:** [Supabase](https://supabase.com) (PostgreSQL, Auth e Storage)
- **Bibliotecas:** supabase-js, Chart.js, jsPDF, docxtemplater
- **Hospedagem:** Vercel (pasta `frontend/`)
- **Backend Flask** (`backend/`, `api/`): API opcional, não usada pelo site publicado

---

## Estrutura

```
.
├── frontend/                 # Site publicado
│   ├── *.html                # Páginas dos módulos
│   ├── js/                   # Lógica de cada módulo
│   │   ├── env.js            # URL e chave pública (anon) do Supabase
│   │   ├── dadosComuns.js    # Listas: viaturas, motoristas, inspetores...
│   │   └── components/       # Layout, PDF, fotos, Word
│   ├── css/                  # Estilos
│   ├── modelos/              # Modelos de documento (Word)
│   ├── manifest.json         # Configuração do app (PWA)
│   └── service-worker.js     # Cache offline do app
├── backend/
│   ├── migrations/           # Scripts SQL do banco (rodar no Supabase)
│   └── ...                   # API Flask (opcional)
├── vercel.json               # Deploy e cabeçalhos de segurança
├── LICENSE                   # Licença de uso
└── README.md
```

---

## Banco de dados (Supabase)

Os scripts ficam em `backend/migrations/`. Para montar um banco do zero, rode no **SQL Editor** do Supabase, nesta ordem:

1. `gml_instalar_tudo.sql` — todas as tabelas, índices e regras básicas
2. `010_bo_fotos.sql` até `012_inspetores.sql` — fotos e lista de inspetores
3. `013_seguranca_acesso_restrito.sql` — **lista de usuários autorizados**
4. `014_inspetor_arlon.sql`
5. `015_relatorio_prazo_dono.sql` — dono do Relatório Diário e prazo de edição
6. `016_relatorio_prazo_26h.sql` — prazo de edição de 26 horas

Os scripts não apagam dados. Se o `013` for rodado de novo, rode o `015` e o `016` logo depois.

### Liberar um novo usuário

1. No Supabase: **Authentication → Users → Add user** (e-mail e senha).
2. No **SQL Editor**, libere o acesso:

```sql
INSERT INTO public.gml_acesso (user_id, email)
SELECT id, email FROM auth.users WHERE email = 'email@da.pessoa'
ON CONFLICT (user_id) DO UPDATE SET ativo = true;
```

Sem esse passo a pessoa consegue entrar, mas **não vê nem grava nada**.

### Bloquear um usuário

```sql
UPDATE public.gml_acesso SET ativo = false WHERE email = 'email@da.pessoa';
```

### Ver quem tem acesso

```sql
SELECT u.email, a.ativo
FROM auth.users u
LEFT JOIN public.gml_acesso a ON a.user_id = u.id
ORDER BY u.email;
```

---

## Publicação

O site é publicado automaticamente pela Vercel a cada `git push` na branch `main`.

Depois de alterar arquivos do site, aumente a versão do cache em `frontend/service-worker.js` (ex.: `v21` → `v22`) para os celulares receberem a atualização.

### Testar localmente

Qualquer servidor de arquivos estáticos serve. Exemplo:

```bash
npx serve frontend
```

---

## Instalar no celular (PWA)

- **Android (Chrome):** menu ⋮ → **Adicionar à tela inicial**
- **iPhone (Safari):** botão Compartilhar → **Adicionar à Tela de Início**
- **Computador (Chrome/Edge):** ícone de instalação na barra de endereço

Se uma atualização não aparecer no celular, feche e abra o app de novo.

---

## Segurança

- **Acesso restrito:** só contas na lista `gml_acesso` leem ou gravam dados (regras RLS no banco).
- **Chaves:** o site usa só a chave pública (`anon`). A chave `service_role` nunca vai para o frontend nem para o GitHub — arquivos `.env` e `env_novo.txt` estão no `.gitignore`.
- **Navegador:** cabeçalhos de segurança (CSP, HSTS, proteção contra clickjacking) em `vercel.json` e bibliotecas externas com versão fixa e verificação de integridade (SRI).
- **Dados pessoais:** o sistema guarda dados pessoais (CPF, RG, placas). Trate-os conforme a LGPD.
- **Recomendado:** manter este repositório **privado** no GitHub e desligar o cadastro público em *Authentication → Sign In / Providers*.

---

## Problemas comuns

| Problema | Solução |
|----------|---------|
| Usuário entra mas não vê dados ou não consegue salvar | A conta não está liberada em `gml_acesso` — veja *Liberar um novo usuário*. |
| Botão **Editar** sumiu no Relatório Diário | O relatório passou das 26 horas ou foi criado por outra pessoa. |
| Mudança não aparece no celular | Feche e abra o app; confira se a versão do cache em `service-worker.js` foi aumentada. |

---

## Autor e licença

Desenvolvido por **João Henrique Fanfa** para a Guarda Municipal de Laguna.

Software proprietário — **todos os direitos reservados**. É proibido copiar, modificar, distribuir ou usar sem autorização por escrito do autor. Termos completos em [LICENSE](LICENSE).
