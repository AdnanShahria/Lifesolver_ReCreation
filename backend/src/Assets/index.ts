import { createTenantModuleRouter } from '../_core/tenantDb';
import { inventoryRoute } from './inventory';
import { orgRoute } from './org';
import { warrantiesVaultRoute } from './warrantiesVault';
import { notificationsRoute, evaluateAllAssetsNotifications, evaluateAssetsNotificationsForUser } from './notifications';
import { integrationsRoute, getPublicAssetShare } from './integrations';

export const assetsRouter = createTenantModuleRouter({
  cacheDomain: 'assets',
  cacheTtlSeconds: 60,
  skipCachePaths: [
    '/vault/',
    '/notifications/evaluate',
    '/notifications/send-digest',
    '/inventory/export/csv',
    '/ocr',
    '/recalls/check',
    '/barcode/lookup'
  ]
});

assetsRouter.route('/', inventoryRoute);
assetsRouter.route('/', orgRoute);
assetsRouter.route('/', warrantiesVaultRoute);
assetsRouter.route('/', integrationsRoute);
assetsRouter.route('/notifications', notificationsRoute);

export { evaluateAllAssetsNotifications, evaluateAssetsNotificationsForUser, getPublicAssetShare };
