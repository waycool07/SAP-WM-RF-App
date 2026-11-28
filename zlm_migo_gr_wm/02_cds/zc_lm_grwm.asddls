"======================================================================
" 02b PROJECTION VIEWS + METADATA EXTENSIONS (Fiori elements UI)
"======================================================================

@EndUserText.label: 'GR WM - Receipt'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
@Search.searchable: true
define root view entity ZC_LM_GRWM_HDR
  provider contract transactional_query
  as projection on ZR_LM_GRWM_HDR
{
  key GrUuid,
      @Search.defaultSearchElement: true
      DocNumber,
      DocType,
      DeliveryNote,
      Plant,
      Warehouse,
      UserStorageLocation,
      Status,
      MaterialDocument,
      MaterialDocumentYear,
      PutawayTrNumber,
      LastChangedAt,
      LocalLastChangedAt,
      _Item : redirected to composition child ZC_LM_GRWM_ITM
}

@EndUserText.label: 'GR WM - Receipt item'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZC_LM_GRWM_ITM
  as projection on ZR_LM_GRWM_ITM
{
  key ItemUuid,
      GrUuid,
      DocItem,
      DeliveryItem,
      Material,
      MaterialText,
      Plant,
      @Consumption.valueHelpDefinition: [{ entity: { name: 'I_StorageLocationStdVH', element: 'StorageLocation' },
                                           additionalBinding: [{ localElement: 'Plant', element: 'Plant' }] }]
      StorageLocation,
      StorageLocationText,
      FixedBin,
      Batch,
      ValuationType,
      StockType,
      Uom,
      OrderQty,
      OpenQty,
      MaxQty,
      EntryQty,
      Unlimited,
      OverDeliveryTolerance,
      SerialProfile,
      Requisitioner,
      AccountAssignment,
      PutawayStorageType,
      PutawayBin,
      LocalLastChangedAt,
      _Receipt : redirected to parent ZC_LM_GRWM_HDR,
      _Serial  : redirected to composition child ZC_LM_GRWM_SER
}

@EndUserText.label: 'GR WM - Serial number'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZC_LM_GRWM_SER
  as projection on ZR_LM_GRWM_SER
{
  key SerUuid,
      GrUuid,
      ItemUuid,
      SerialNo,
      _Item    : redirected to parent ZC_LM_GRWM_ITM,
      _Receipt : redirected to ZC_LM_GRWM_HDR
}
