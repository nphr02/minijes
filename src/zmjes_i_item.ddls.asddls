@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Journal Entry Item Interface view'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZMJES_I_ITEM
  as select from zmjes_item
  association to parent ZMJES_I_HEADER as _Header on $projection.JesId = _Header.JesId
{
  key jesid                       as JesId,
  key itemno                      as AccountingDocumentItem,
      koart                       as FinancialAccountType,
      racct                       as GLAccount,
      @Semantics.amount.currencyCode: 'TransactionCurrency'
      wsl                         as AmountInTransactionCurrency,
      _Header.TransactionCurrency as TransactionCurrency,
      _Header // Make association public
}
