# Versão Google Play — teste de 7 dias e compra vitalícia

## Como funciona

1. O usuário instala o app e faz o onboarding. Nesse momento começa o contador
   local de **7 dias** (`EntitlementService.startTrial`).
2. Durante o teste, todos os recursos ficam liberados.
3. Ao completar 7 dias, `_Root` mostra a tela de bloqueio (`PaywallScreen`) com
   aviso e opção de compra.
4. A compra é um **produto único (vitalício)** pelo Google Play Billing, ID
   `zoom_lifetime`. Depois de paga, a licença fica salva no aparelivo e o app
   volta a funcionar **100% offline**.
5. "Restaurar compra" consulta a conta Google e recupera a licença em outro
   aparelho ou após reinstalação.

> O Google Play não oferece "teste grátis" para produto único — apenas para
> assinaturas. Por isso o teste de 7 dias é controlado localmente. A cobrança
> em si precisa de internet uma vez; o uso diário do app continua offline.

## Configuração no Play Console

1. **Criar app** com o pacote `br.com.zmove.zoom`.
2. Em **Monetização → Produtos → Produtos únicos**, criar:
   - ID do produto: `zoom_lifetime`
   - Nome: `ZOOM — versão vitalícia`
   - Preço: definir conforme a moeda da loja.
   - Ativar o produto e **publicá-lo** (produto em rascunho não aparece no app).
3. Em **Teste interno**, adicionar os e-mails dos testadores e instalar via
   link de teste. A compra em teste não cobra valor real.
4. Enviar o AAB:

   ```powershell
   flutter build appbundle --release
   ```

   Arquivo: `build\app\outputs\bundle\release\app-release.aab`.

5. Preencher dados de tela, política de privacidade e declaração de permissões.
6. Publicar em produção quando validado.

## Atualizações

O `pubspec.yaml` está em `1.0.0+1` (`versionName 1.0.0`, `versionCode 1`).
Para cada novo upload, aumente o número após o `+` (ex.: `1.0.0+2`).

## Notas técnicas

- Assinatura release: `android/app/upload-keystore.jks`, alias `upload`.
- `android/app/proguard-rules.pro` é obrigatório no release (R8).
- Permissão `com.android.vending.BILLING` declarada no `AndroidManifest.xml`.
- Em Windows/desktop não há Play Billing, então o bloqueio é desativado e o
  app fica totalmente liberado para testes locais.
