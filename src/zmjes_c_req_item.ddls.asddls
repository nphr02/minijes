@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Requestor App Item projection view'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define view entity ZMJES_C_REQ_ITEM
  as projection on ZMJES_I_ITEM
{
  key JesId,
  key AccountingDocumentItem,
      FinancialAccountType,
      GLAccount,
      @Semantics.amount.currencyCode: 'TransactionCurrency'
      AmountInTransactionCurrency,
      TransactionCurrency,
      /* Associations */
      _Header : redirected to parent ZMJES_C_REQ_HEADER
}
