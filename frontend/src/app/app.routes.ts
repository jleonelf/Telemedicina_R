import { clinicAdminGuard } from './core/guards/clinic-admin.guard';
import { Routes } from '@angular/router';
import { authGuard } from './core/guards/auth.guard';
import { panelGuard, adminOnlyGuard, staffGuard } from './core/guards/panel-access.guard';
import { tenantGuard } from './core/guards/tenant.guard';
import { clinicaGuard } from './core/guards/clinica.guard';
import { superAdminGuard } from './core/guards/super-admin.guard';
import { permissionsGuard } from './core/guards/permissions.guard';
import { prescriptionAccessGuard } from './features/medical-records/prescriptions/guards/prescription-access.guard';
import { treatmentAccessGuard } from './features/medical-records/treatments/guards/treatment-access.guard';
import { reportsAccessGuard } from './features/analytics/reportes/guards/reports-access.guard';
import { backupAccessGuard } from './features/admin/backups/guards/backup-access.guard';

export const routes: Routes = [
  {
    path: '',
    loadComponent: () => import('./features/home/home').then((m) => m.Home),
    title: 'Hospital San Juan de Dios - Telemedicina',
  },
  // =========================================================================
  // 0. CU32: ONBOARDING INSTITUCIONAL PÚBLICO
  // =========================================================================
  {
    path: 'solicitud-alta',
    loadComponent: () =>
      import('./features/tenants/public-onboarding/public-onboarding.component').then(
        (m) => m.PublicOnboardingComponent
      ),
    title: 'Hospital San Juan de Dios - Solicitud de Alta Institucional',
  },
  {
    path: 'seguimiento-solicitud',
    redirectTo: 'solicitud-alta',
  },
  // =========================================================================
  // 1. MÓDULO CANÓNICO: AUTH (CU01, CU02, CU23, CU24, CU26)
  // =========================================================================
  {
    path: 'login',
    loadComponent: () => import('./features/auth/login/login').then((m) => m.Login),
    title: 'Hospital San Juan de Dios - Iniciar Sesión',
  },
  {
    path: 'logout',
    loadComponent: () => import('./features/auth/logout/logout').then((m) => m.Logout),
    title: 'Hospital San Juan de Dios - Cierre de Sesión',
  },
  {
    path: 'register',
    loadComponent: () => import('./features/auth/register/register').then((m) => m.Register),
    title: 'Hospital San Juan de Dios - Crear Cuenta',
  },
  {
    path: 'recuperar',
    loadComponent: () =>
      import('./features/auth/password-recovery/recover/recover').then((m) => m.Recover),
    title: 'Hospital San Juan de Dios - Recuperar Contraseña',
  },
  {
    path: 'cambiar-contrasena-temporal',
    loadComponent: () =>
      import('./features/auth/change-temporary-password/change-temporary-password').then(
        (m) => m.ChangeTemporaryPassword,
      ),
    title: 'Hospital San Juan de Dios - Cambiar Contraseña Temporal',
  },
  {
    path: 'recuperar-contrasena',
    loadComponent: () =>
      import('./features/auth/password-recovery/reset-password/reset-password').then(
        (m) => m.ResetPassword,
      ),
    title: 'Hospital San Juan de Dios - Restablecer Contraseña',
  },
  {
    path: 'usuarios',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/auth/users-management/users-page/users-page').then((m) => m.UsersPage),
    title: 'Hospital San Juan de Dios - Gestión de Usuarios',
  },
  {
    path: 'roles',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/auth/roles-permissions/roles-page/roles-page').then((m) => m.RolesPage),
    title: 'Hospital San Juan de Dios - Roles y Permisos',
  },
  {
    path: 'bitacora',
    redirectTo: '/admin/bitacora',
  },
  {
    path: 'audit',
    redirectTo: '/admin/bitacora',
  },
  {
    path: 'audit-log',
    redirectTo: '/admin/bitacora',
  },

  // =========================================================================
  // 1b. PANEL DE ADMINISTRACIÓN MULTITENANT (/admin)
  // Layout + dashboard + clínicas SaaS. Canónica de bitácora: /admin/bitacora.
  // =========================================================================
  {
    path: 'admin',
    canActivate: [authGuard, tenantGuard, clinicaGuard, panelGuard],
    loadComponent: () =>
      import('./features/admin/admin-layout/admin-layout').then((m) => m.AdminLayout),
    children: [
      {
        path: 'configuracion-entidad', canActivate: [adminOnlyGuard, clinicAdminGuard],
        loadComponent: () => import('./features/tenants/entity-configuration/entity-configuration').then(m => m.EntityConfiguration),
      },
      {
        path: '',
        redirectTo: 'dashboard',
        pathMatch: 'full',
      },
      {
        path: 'dashboard',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/admin/admin-dashboard/admin-dashboard').then((m) => m.AdminDashboard),
        title: 'Hospital San Juan de Dios - Panel Administrador',
      },
      {
        path: 'planes',
        canActivate: [superAdminGuard],
        loadComponent: () => import('./features/auth/planes/planes-page').then((m) => m.PlanesPage),
        title: 'Catálogo de planes de suscripción',
      },
      {
        path: 'clinicas',
        canActivate: [superAdminGuard],
        loadComponent: () =>
          import('./features/admin/clinicas/clinicas-list').then((m) => m.ClinicasList),
        title: 'Hospital San Juan de Dios - Gestión de Clínicas',
      },
      {
        path: 'tenants',
        canActivate: [superAdminGuard],
        loadComponent: () =>
          import('./features/tenants/tenant-management/tenant-management.component').then(
            (m) => m.TenantManagementComponent
          ),
        title: 'Hospital San Juan de Dios - Gestión de Tenants',
      },
      {
        path: 'tenant-requests',
        canActivate: [superAdminGuard],
        loadComponent: () =>
          import('./features/tenants/tenant-management/tenant-management.component').then(
            (m) => m.TenantManagementComponent
          ),
        title: 'Hospital San Juan de Dios - Solicitudes de Ingreso',
      },
      {
        path: 'suscripcion',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/tenants/subscription-payment/subscription-payment.component').then(
            (m) => m.SubscriptionPaymentComponent
          ),
        title: 'Hospital San Juan de Dios - Suscripción y Pagos',
      },
      {
        path: 'consumo',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/tenants/subscription-payment/usage-billing/usage-billing.component').then(
            (m) => m.UsageBillingComponent
          ),
        title: 'Plan y consumo de la entidad',
      },
      {
        path: 'solicitar-baja',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/tenants/deactivation-request/deactivation-request.component').then(
            (m) => m.DeactivationRequestComponent
          ),
        title: 'Hospital San Juan de Dios - Solicitar Baja de Entidad',
      },
      {
        path: 'usuarios',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/auth/users-management/users-page/users-page').then(
            (m) => m.UsersPage,
          ),
        title: 'Hospital San Juan de Dios - Gestión de Usuarios',
      },
      {
        path: 'roles',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/auth/roles-permissions/roles-page/roles-page').then(
            (m) => m.RolesPage,
          ),
        title: 'Hospital San Juan de Dios - Roles y Permisos',
      },
      {
        path: 'medicos/vinculaciones',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/appointments/doctor-entity-links/admin/doctor-entity-links-admin').then(
            (m) => m.DoctorEntityLinksAdmin,
          ),
        title: 'Hospital San Juan de Dios - Vínculos Médicos',
      },
      {
        path: 'medicos',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/appointments/doctor-profile/medicos-list/medicos-list').then(
            (m) => m.MedicosList,
          ),
        title: 'Hospital San Juan de Dios - Directorio Médico',
      },
      {
        path: 'medicos/nuevo',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/appointments/doctor-profile/medico-nuevo/medico-nuevo').then(
            (m) => m.MedicoNuevo,
          ),
        title: 'Hospital San Juan de Dios - Nuevo Perfil Médico',
      },
      {
        path: 'medicos/:id',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/appointments/doctor-profile/medico-detail/medico-detail').then(
            (m) => m.MedicoDetail,
          ),
        title: 'Hospital San Juan de Dios - Perfil Médico',
      },
      {
        path: 'pacientes',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/patient-profile/patient-list/patient-list').then(
            (m) => m.PatientList,
          ),
        title: 'Hospital San Juan de Dios - Lista de Pacientes',
      },
      {
        path: 'pacientes/nuevo',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/patient-profile/patient-form/patient-form').then(
            (m) => m.PatientForm,
          ),
        title: 'Hospital San Juan de Dios - Nuevo Paciente',
      },
      {
        path: 'pacientes/:id/editar',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/patient-profile/patient-form/patient-form').then(
            (m) => m.PatientForm,
          ),
        title: 'Hospital San Juan de Dios - Editar Paciente',
      },
      {
        path: 'pacientes/:id',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/patient-profile/patient-detail/patient-detail').then(
            (m) => m.PatientDetail,
          ),
        title: 'Hospital San Juan de Dios - Expediente del Paciente',
      },
      {
        path: 'pacientes/:id/hce',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/hce/hce-timeline/hce-timeline').then(
            (m) => m.HceTimeline,
          ),
        title: 'Hospital San Juan de Dios - Historia Clínica Electrónica',
      },
      {
        path: 'pacientes/:id/consultas/nueva',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/hce/consulta-editor/consulta-editor').then(
            (m) => m.ConsultaEditor,
          ),
        title: 'Hospital San Juan de Dios - Registrar Consulta Médica',
      },
      {
        path: 'consultas',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/appointments/consultas/consultas').then((m) => m.ConsultasComponent),
        title: 'Hospital San Juan de Dios - Consultas y Citas',
      },
      {
        path: 'inicio-medico',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/admin/medico-inicio/medico-inicio').then((m) => m.MedicoInicio),
        title: 'Hospital San Juan de Dios - Inicio Médico',
      },
      {
        path: 'agenda',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/appointments/agenda/medical-agenda-page/medical-agenda-page').then(
            (m) => m.MedicalAgendaPage,
          ),
        title: 'Hospital San Juan de Dios - Agenda Médica',
      },
      {
        path: 'consulta-virtual',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/admin/consulta-virtual/consulta-virtual').then(
            (m) => m.ConsultaVirtualComponent,
          ),
        title: 'Hospital San Juan de Dios - Consulta Virtual',
      },
      {
        path: 'cola',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/appointments/live-queue/cola-operativa/cola-operativa').then(
            (m) => m.ColaOperativa,
          ),
        title: 'Hospital San Juan de Dios - Fila Virtual del Día',
      },
      {
        path: 'lista-espera',
        canActivate: [staffGuard, permissionsGuard],
        data: { permissions: ['waitlist:read'] },
        loadComponent: () =>
          import('./features/appointments/waitlist/gestion-lista-espera/gestion-lista-espera').then(
            (m) => m.GestionListaEspera,
          ),
        title: 'Hospital San Juan de Dios - Lista de Espera',
      },
      {
        path: 'fichas',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/fichas/ficha-list/ficha-list').then(
            (m) => m.FichaListComponent,
          ),
        title: 'Hospital San Juan de Dios - Fichas Médicas',
      },
      {
        path: 'fichas/nueva',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/fichas/ficha-emision/ficha-emision').then(
            (m) => m.FichaEmisionComponent,
          ),
        title: 'Hospital San Juan de Dios - Emitir Ficha Médica',
      },
      {
        path: 'fichas/:id',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/fichas/ficha-detalle/ficha-detalle').then(
            (m) => m.FichaDetalleComponent,
          ),
        title: 'Hospital San Juan de Dios - Expediente Ficha Médica',
      },

      // CU10: Órdenes de Laboratorio (bajo /admin para mantener sidebar izquierdo)
      {
        path: 'ordenes-laboratorio',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/laboratory-orders/components/laboratory-order-list/laboratory-order-list').then(
            (m) => m.LaboratoryOrderList,
          ),
        title: 'Hospital San Juan de Dios - Órdenes de Laboratorio',
      },
      {
        path: 'ordenes-laboratorio/nueva',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/laboratory-orders/components/laboratory-order-form/laboratory-order-form').then(
            (m) => m.LaboratoryOrderForm,
          ),
        title: 'Hospital San Juan de Dios - Nueva Orden de Laboratorio',
      },
      {
        path: 'ordenes-laboratorio/:id',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/laboratory-orders/components/laboratory-order-detail/laboratory-order-detail').then(
            (m) => m.LaboratoryOrderDetail,
          ),
        title: 'Hospital San Juan de Dios - Detalle Orden de Laboratorio',
      },
      {
        path: 'ordenes-laboratorio/:id/editar',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/laboratory-orders/components/laboratory-order-form/laboratory-order-form').then(
            (m) => m.LaboratoryOrderForm,
          ),
        title: 'Hospital San Juan de Dios - Editar Orden de Laboratorio',
      },

      // CU12: Documentos Clínicos (bajo /admin para mantener sidebar izquierdo)
      {
        path: 'documentos',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/documentos/components/document-list/document-list').then(
            (m) => m.DocumentList,
          ),
        title: 'Hospital San Juan de Dios - Documentos Clínicos',
      },
      {
        path: 'documentos/:id',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/medical-records/documentos/components/document-detail/document-detail').then(
            (m) => m.DocumentDetail,
          ),
        title: 'Hospital San Juan de Dios - Detalle de Documento',
      },

      // CU11: Resultados de Laboratorio (carga manual, consulta, revisión de pendientes). Rutas estáticas antes de ':id'.
      {
        path: 'resultados-laboratorio',
        canActivate: [staffGuard, permissionsGuard],
        data: { permissions: ['lab_results:read'] },
        loadComponent: () =>
          import(
            './features/medical-records/documentos/resultados-laboratorio/components/laboratory-result-list/laboratory-result-list'
          ).then((m) => m.LaboratoryResultList),
        title: 'Hospital San Juan de Dios - Resultados de Laboratorio',
      },
      {
        path: 'resultados-laboratorio/nuevo',
        canActivate: [staffGuard, permissionsGuard],
        data: { permissions: ['lab_results:create'] },
        loadComponent: () =>
          import(
            './features/medical-records/documentos/resultados-laboratorio/components/laboratory-result-form/laboratory-result-form'
          ).then((m) => m.LaboratoryResultForm),
        title: 'Hospital San Juan de Dios - Cargar Resultado de Laboratorio',
      },
      {
        path: 'resultados-laboratorio/revision',
        canActivate: [staffGuard, permissionsGuard],
        data: { permissions: ['lab_results:review'] },
        loadComponent: () =>
          import(
            './features/medical-records/documentos/resultados-laboratorio/components/laboratory-result-review/laboratory-result-review'
          ).then((m) => m.LaboratoryResultReview),
        title: 'Hospital San Juan de Dios - Revisión de Resultados Pendientes',
      },
      // CU11 (bloque B): fuentes, importación por lote, informe y reintento. Exigen lab_results:sync.
      {
        path: 'resultados-laboratorio/fuentes',
        canActivate: [staffGuard, permissionsGuard],
        data: { permissions: ['lab_results:sync'] },
        loadComponent: () =>
          import(
            './features/medical-records/documentos/resultados-laboratorio/components/laboratory-sources/laboratory-sources'
          ).then((m) => m.LaboratorySources),
        title: 'Hospital San Juan de Dios - Fuentes de Laboratorio',
      },
      {
        path: 'resultados-laboratorio/sincronizaciones',
        canActivate: [staffGuard, permissionsGuard],
        data: { permissions: ['lab_results:sync'] },
        loadComponent: () =>
          import(
            './features/medical-records/documentos/resultados-laboratorio/components/laboratory-sync-list/laboratory-sync-list'
          ).then((m) => m.LaboratorySyncList),
        title: 'Hospital San Juan de Dios - Sincronizaciones de Laboratorio',
      },
      {
        path: 'resultados-laboratorio/sincronizaciones/importar',
        canActivate: [staffGuard, permissionsGuard],
        data: { permissions: ['lab_results:sync'] },
        loadComponent: () =>
          import(
            './features/medical-records/documentos/resultados-laboratorio/components/laboratory-sync-import/laboratory-sync-import'
          ).then((m) => m.LaboratorySyncImport),
        title: 'Hospital San Juan de Dios - Importar Lote de Resultados',
      },
      {
        path: 'resultados-laboratorio/sincronizaciones/:id',
        canActivate: [staffGuard, permissionsGuard],
        data: { permissions: ['lab_results:sync'] },
        loadComponent: () =>
          import(
            './features/medical-records/documentos/resultados-laboratorio/components/laboratory-sync-detail/laboratory-sync-detail'
          ).then((m) => m.LaboratorySyncDetail),
        title: 'Hospital San Juan de Dios - Informe de Sincronización',
      },
      {
        path: 'resultados-laboratorio/:id',
        canActivate: [staffGuard, permissionsGuard],
        data: { permissions: ['lab_results:read'] },
        loadComponent: () =>
          import(
            './features/medical-records/documentos/resultados-laboratorio/components/laboratory-result-detail/laboratory-result-detail'
          ).then((m) => m.LaboratoryResultDetail),
        title: 'Hospital San Juan de Dios - Detalle de Resultado de Laboratorio',
      },

      {
        path: 'recetas/emitir',
        canActivate: [staffGuard, prescriptionAccessGuard],
        data: { roles: ['doctor'] },
        loadComponent: () =>
          import(
            './features/medical-records/prescriptions/pages/prescription-issue/prescription-issue'
          ).then((m) => m.PrescriptionIssue),
        title: 'Hospital San Juan de Dios - Emitir Receta',
      },
      {
        path: 'recetas/:id',
        canActivate: [staffGuard, prescriptionAccessGuard],
        loadComponent: () =>
          import(
            './features/medical-records/prescriptions/pages/prescription-detail/prescription-detail'
          ).then((m) => m.PrescriptionDetail),
        title: 'Hospital San Juan de Dios - Detalle de Receta',
      },
      {
        path: 'recetas',
        canActivate: [staffGuard, prescriptionAccessGuard],
        loadComponent: () =>
          import(
            './features/medical-records/prescriptions/pages/prescription-list/prescription-list'
          ).then((m) => m.PrescriptionList),
        title: 'Hospital San Juan de Dios - Recetas Médicas',
      },
      // CU17: Tratamientos médicos (staff/médico)
      {
        path: 'tratamientos/crear',
        canActivate: [staffGuard, treatmentAccessGuard],
        data: { roles: ['doctor'] },
        loadComponent: () =>
          import(
            './features/medical-records/treatments/pages/treatment-create/treatment-create'
          ).then((m) => m.TreatmentCreate),
        title: 'Hospital San Juan de Dios - Crear Plan de Tratamiento',
      },
      {
        path: 'tratamientos/avisos',
        canActivate: [staffGuard, treatmentAccessGuard],
        loadComponent: () =>
          import(
            './features/medical-records/treatments/pages/treatment-alerts/treatment-alerts'
          ).then((m) => m.TreatmentAlerts),
        title: 'Hospital San Juan de Dios - Avisos de Tratamiento',
      },
      {
        path: 'tratamientos/:id/cronograma',
        canActivate: [staffGuard, treatmentAccessGuard],
        loadComponent: () =>
          import(
            './features/medical-records/treatments/pages/treatment-schedule/treatment-schedule'
          ).then((m) => m.TreatmentSchedule),
        title: 'Hospital San Juan de Dios - Cronograma de Tratamiento',
      },
      {
        path: 'tratamientos/:id',
        canActivate: [staffGuard, treatmentAccessGuard],
        loadComponent: () =>
          import(
            './features/medical-records/treatments/pages/treatment-detail/treatment-detail'
          ).then((m) => m.TreatmentDetail),
        title: 'Hospital San Juan de Dios - Detalle de Tratamiento',
      },
      {
        path: 'tratamientos',
        canActivate: [staffGuard, treatmentAccessGuard],
        loadComponent: () =>
          import(
            './features/medical-records/treatments/pages/treatment-list/treatment-list'
          ).then((m) => m.TreatmentList),
        title: 'Hospital San Juan de Dios - Tratamientos Médicos',
      },
      {
        path: 'teleconsulta',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/admin/consulta-virtual/consulta-virtual').then((m) => m.ConsultaVirtualComponent),
        title: 'Hospital San Juan de Dios - Teleconsulta y Chat',
      },
      {
        path: 'teleconsulta/:id',
        canActivate: [staffGuard],
        loadComponent: () =>
          import('./features/admin/consulta-virtual/consulta-virtual').then((m) => m.ConsultaVirtualComponent),
        title: 'Hospital San Juan de Dios - Teleconsulta y Chat',
      },
      {
        // Sin vista lista propia de HCE: se accede por paciente.
        path: 'hce',
        redirectTo: 'pacientes',
      },
      {
        path: 'documentos',
        canActivate: [staffGuard],
        loadComponent: () =>
          import(
            './features/medical-records/documentos/components/document-list/document-list'
          ).then((m) => m.DocumentList),
        title: 'Hospital San Juan de Dios - Documentos Clínicos',
      },
      {
        path: 'documentos/:id',
        canActivate: [staffGuard],
        loadComponent: () =>
          import(
            './features/medical-records/documentos/components/document-detail/document-detail'
          ).then((m) => m.DocumentDetail),
        title: 'Hospital San Juan de Dios - Detalle de Documento',
      },
      {
        path: 'bitacora',
        canActivate: [adminOnlyGuard],
        loadComponent: () =>
          import('./features/auth/audit/bitacora-page').then((m) => m.BitacoraPage),
        title: 'Hospital San Juan de Dios - Bitácora de Auditoría',
      },
      {
        path: 'backups',
        canActivate: [backupAccessGuard],
        loadComponent: () =>
          import('./features/admin/backups/backups-page/backups-page').then(
            (m) => m.BackupsPage,
          ),
        title: 'Hospital San Juan de Dios - Copias de Seguridad',
      },
      {
        path: 'notificaciones',
        loadComponent: () =>
          import('./features/communications/notificaciones/notificaciones-center.component').then(
            (m) => m.NotificacionesCenterComponent,
          ),
        title: 'Hospital San Juan de Dios - Notificaciones',
      },
    ],
  },
  {
    path: 'mis-vinculaciones-medico',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/doctor-entity-links/inbox/doctor-entity-links-inbox').then(
        (m) => m.DoctorEntityLinksInbox,
      ),
    title: 'Hospital San Juan de Dios - Mis Vínculos Médicos',
  },
  {
    path: 'clinica-inactiva',
    loadComponent: () =>
      import('./features/errors/clinica-inactiva/clinica-inactiva').then(
        (m) => m.ClinicaInactiva,
      ),
    title: 'Hospital San Juan de Dios - Clínica Inactiva',
  },
  {
    path: 'sin-permisos',
    loadComponent: () =>
      import('./features/errors/sin-permisos/sin-permisos').then((m) => m.SinPermisos),
    title: 'Hospital San Juan de Dios - Acceso Denegado',
  },

  // =========================================================================
  // 2. MÓDULO CANÓNICO: APPOINTMENTS (CU04 - Gestión Médica y Agendas)
  // =========================================================================
  {
    path: 'medicos',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/doctor-profile/medicos-list/medicos-list').then(
        (m) => m.MedicosList,
      ),
    title: 'Hospital San Juan de Dios - Médicos',
  },
  {
    path: 'medicos/nuevo',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/doctor-profile/medico-nuevo/medico-nuevo').then(
        (m) => m.MedicoNuevo,
      ),
    title: 'Hospital San Juan de Dios - Nuevo Perfil Médico',
  },
  {
    path: 'medicos/:id',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/doctor-profile/medico-detail/medico-detail').then(
        (m) => m.MedicoDetail,
      ),
    title: 'Hospital San Juan de Dios - Perfil Médico',
  },
  {
    path: 'mi-perfil-medico',
    canActivate: [authGuard],
    data: { miPerfil: true },
    loadComponent: () =>
      import('./features/appointments/doctor-profile/medico-detail/medico-detail').then(
        (m) => m.MedicoDetail,
      ),
    title: 'Hospital San Juan de Dios - Mi Perfil Médico',
  },
  {
    path: 'doctor-dashboard',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/doctor-profile/doctor-dashboard/doctor-dashboard').then(
        (m) => m.DoctorDashboard,
      ),
    title: 'Hospital San Juan de Dios - Panel Médico',
  },
  {
    path: 'appointments/agenda',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/agenda/medical-agenda-page/medical-agenda-page').then(
        (m) => m.MedicalAgendaPage,
      ),
    title: 'Hospital San Juan de Dios - Agenda Médica',
  },
  {
    path: 'agenda',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/agenda/medical-agenda-page/medical-agenda-page').then(
        (m) => m.MedicalAgendaPage,
      ),
    title: 'Hospital San Juan de Dios - Agenda Médica',
  },
  {
    path: 'medicos/:id/agenda',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/agenda/medical-agenda-page/medical-agenda-page').then(
        (m) => m.MedicalAgendaPage,
      ),
    title: 'Hospital San Juan de Dios - Agenda Médica',
  },
  {
    path: 'appointments/consultas',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/consultas/consultas').then((m) => m.ConsultasComponent),
    title: 'Hospital San Juan de Dios - Consultas y Citas',
  },
  {
    path: 'consultas',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/consultas/consultas').then((m) => m.ConsultasComponent),
    title: 'Hospital San Juan de Dios - Consultas y Citas',
  },
  {
    path: 'citas',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/consultas/consultas').then((m) => m.ConsultasComponent),
    title: 'Hospital San Juan de Dios - Gestión de Citas',
  },
  {
    path: 'mis-citas',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/mis-citas/mis-citas.component').then(
        (m) => m.MisCitasComponent
      ),
    title: 'Hospital San Juan de Dios - Mis Citas',
  },
  // =========================================================================
  // CU19: Pagos de citas y teleconsultas + comprobantes digitales
  // =========================================================================
  {
    path: 'pagos/resultado',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/payments/payment-result/payment-result.component').then(
        (m) => m.PaymentResultComponent
      ),
    title: 'Hospital San Juan de Dios - Resultado del Pago',
  },
  {
    path: 'pagos/checkout/:idCita',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/payments/payment-checkout/payment-checkout.component').then(
        (m) => m.PaymentCheckoutComponent
      ),
    title: 'Hospital San Juan de Dios - Pago en Línea',
  },
  {
    path: 'pagos',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/payments/payment-history/payment-history.component').then(
        (m) => m.PaymentHistoryComponent
      ),
    title: 'Hospital San Juan de Dios - Mis Pagos',
  },
  {
    path: 'mi-cola',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/live-queue/mi-cola/mi-cola').then((m) => m.MiCola),
    title: 'Hospital San Juan de Dios - Mi Turno en Fila',
  },
  {
    path: 'mi-lista-espera',
    canActivate: [authGuard, permissionsGuard],
    data: { permissions: ['waitlist:read'] },
    loadComponent: () =>
      import('./features/appointments/waitlist/mi-lista-espera/mi-lista-espera').then(
        (m) => m.MiListaEspera,
      ),
    title: 'Hospital San Juan de Dios - Mi Lista de Espera',
  },
  {
    path: 'especialistas',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/appointments/specialist-search/specialist-search.component').then(
        (m) => m.SpecialistSearchComponent
      ),
    title: 'Hospital San Juan de Dios - Buscar Especialistas',
  },
  {
    path: 'appointments/specialist-search',
    redirectTo: 'especialistas',
  },

  // =========================================================================
  // 3. MÓDULO CANÓNICO: MEDICAL_RECORDS (CU03 - Pacientes y Expedientes, CU28 - HCE)
  // =========================================================================
  {
    path: 'pacientes',
    canActivate: [authGuard],
    children: [
      {
        path: '',
        loadComponent: () =>
          import('./features/medical-records/patient-profile/patient-list/patient-list').then(
            (m) => m.PatientList,
          ),
        title: 'Hospital San Juan de Dios - Lista de Pacientes',
      },
      {
        path: 'triage',
        loadComponent: () =>
          import('./features/medical-records/triage/triage.component').then(
            (m) => m.TriageComponent,
          ),
        title: 'Hospital San Juan de Dios - Triaje y Evaluación de Urgencias',
      },
      {
        path: 'nuevo',
        loadComponent: () =>
          import('./features/medical-records/patient-profile/patient-form/patient-form').then(
            (m) => m.PatientForm,
          ),
        title: 'Hospital San Juan de Dios - Nuevo Paciente',
      },
      {
        path: ':id',
        loadComponent: () =>
          import('./features/medical-records/patient-profile/patient-detail/patient-detail').then(
            (m) => m.PatientDetail,
          ),
        title: 'Hospital San Juan de Dios - Expediente del Paciente',
      },
      {
        path: ':id/editar',
        loadComponent: () =>
          import('./features/medical-records/patient-profile/patient-form/patient-form').then(
            (m) => m.PatientForm,
          ),
        title: 'Hospital San Juan de Dios - Editar Paciente',
      },
      {
        path: ':id/hce',
        loadComponent: () =>
          import('./features/medical-records/hce/hce-timeline/hce-timeline').then(
            (m) => m.HceTimeline,
          ),
        title: 'Hospital San Juan de Dios - Historia Clínica Electrónica',
      },
      {
        path: ':id/consultas/nueva',
        loadComponent: () =>
          import('./features/medical-records/hce/consulta-editor/consulta-editor').then(
            (m) => m.ConsultaEditor,
          ),
        title: 'Hospital San Juan de Dios - Registrar Consulta Médica',
      },
    ],
  },
  {
    path: 'fichas',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/fichas/ficha-list/ficha-list').then(
        (m) => m.FichaListComponent,
      ),
    title: 'Hospital San Juan de Dios - Fichas Médicas',
  },
  {
    path: 'fichas/nueva',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/fichas/ficha-emision/ficha-emision').then(
        (m) => m.FichaEmisionComponent,
      ),
    title: 'Hospital San Juan de Dios - Emitir Ficha Médica',
  },
  {
    path: 'fichas/:id',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/fichas/ficha-detalle/ficha-detalle').then(
        (m) => m.FichaDetalleComponent,
      ),
    title: 'Hospital San Juan de Dios - Expediente Ficha Médica',
  },
  {
    path: 'documentos',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/documentos/components/document-list/document-list').then(
        (m) => m.DocumentList,
      ),
    title: 'Hospital San Juan de Dios - Documentos Clínicos',
  },
  {
    path: 'documentos/:id',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/documentos/components/document-detail/document-detail').then(
        (m) => m.DocumentDetail,
      ),
    title: 'Hospital San Juan de Dios - Detalle de Documento',
  },
  {
    path: 'documentos/paciente/:idPaciente/documento/:id',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/documentos/components/document-detail/document-detail').then(
        (m) => m.DocumentDetail,
      ),
    title: 'Hospital San Juan de Dios - Documento del Paciente',
  },
  {
    path: 'mis-documentos',
    canActivate: [authGuard],
    data: { modo: 'me' },
    loadComponent: () =>
      import('./features/medical-records/documentos/components/document-list/document-list').then(
        (m) => m.DocumentList,
      ),
    title: 'Hospital San Juan de Dios - Mis Documentos Clínicos',
  },
  {
    path: 'mis-documentos/:id',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/documentos/components/document-detail/document-detail').then(
        (m) => m.DocumentDetail,
      ),
    title: 'Hospital San Juan de Dios - Mi Documento',
  },

  // CU10: Órdenes de Laboratorio
  {
    path: 'ordenes-laboratorio',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/laboratory-orders/components/laboratory-order-list/laboratory-order-list').then(
        (m) => m.LaboratoryOrderList,
      ),
    title: 'Hospital San Juan de Dios - Órdenes de Laboratorio',
  },
  {
    path: 'ordenes-laboratorio/nueva',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/laboratory-orders/components/laboratory-order-form/laboratory-order-form').then(
        (m) => m.LaboratoryOrderForm,
      ),
    title: 'Hospital San Juan de Dios - Nueva Orden de Laboratorio',
  },
  {
    path: 'ordenes-laboratorio/:id',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/laboratory-orders/components/laboratory-order-detail/laboratory-order-detail').then(
        (m) => m.LaboratoryOrderDetail,
      ),
    title: 'Hospital San Juan de Dios - Detalle Orden de Laboratorio',
  },
  {
    path: 'ordenes-laboratorio/:id/editar',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/laboratory-orders/components/laboratory-order-form/laboratory-order-form').then(
        (m) => m.LaboratoryOrderForm,
      ),
    title: 'Hospital San Juan de Dios - Editar Orden de Laboratorio',
  },

  {
    path: 'mis-documentos',
    canActivate: [authGuard],
    data: { modo: 'me' },
    loadComponent: () =>
      import('./features/medical-records/documentos/components/document-list/document-list').then(
        (m) => m.DocumentList,
      ),
    title: 'Hospital San Juan de Dios - Mis Documentos Clínicos',
  },
  {
    path: 'mis-documentos/:id',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/documentos/components/document-detail/document-detail').then(
        (m) => m.DocumentDetail,
      ),
    title: 'Hospital San Juan de Dios - Mi Documento',
  },
  // CU16: orden obligatorio emitir → :id → base para que `emitir` nunca se
  // interprete como identificador. La ruta pública sigue sin `authGuard`.
  {
    path: 'medicamentos',
    canActivate: [authGuard, prescriptionAccessGuard],
    data: { roles: ['admin'] },
    loadComponent: () =>
      import('./features/medical-records/prescriptions/pages/medicine-products/medicine-products').then(
        (m) => m.MedicineProducts,
      ),
    title: 'Hospital San Juan de Dios - Productos farmacológicos',
  },
  {
    path: 'recetas/emitir',
    canActivate: [authGuard, prescriptionAccessGuard],
    data: { roles: ['doctor'] },
    loadComponent: () =>
      import('./features/medical-records/prescriptions/pages/prescription-issue/prescription-issue').then(
        (m) => m.PrescriptionIssue,
      ),
    title: 'Hospital San Juan de Dios - Emitir Receta',
  },
  {
    path: 'recetas/:id',
    canActivate: [authGuard, prescriptionAccessGuard],
    loadComponent: () =>
      import('./features/medical-records/prescriptions/pages/prescription-detail/prescription-detail').then(
        (m) => m.PrescriptionDetail,
      ),
    title: 'Hospital San Juan de Dios - Detalle de Receta',
  },
  {
    path: 'recetas',
    canActivate: [authGuard, prescriptionAccessGuard],
    loadComponent: () =>
      import('./features/medical-records/prescriptions/pages/prescription-list/prescription-list').then(
        (m) => m.PrescriptionList,
      ),
    title: 'Hospital San Juan de Dios - Recetas Médicas',
  },
  // CU17: Tratamientos médicos (médico y paciente titular)
  {
    path: 'tratamientos/crear',
    canActivate: [authGuard, treatmentAccessGuard],
    data: { roles: ['doctor'] },
    loadComponent: () =>
      import(
        './features/medical-records/treatments/pages/treatment-create/treatment-create'
      ).then((m) => m.TreatmentCreate),
    title: 'Hospital San Juan de Dios - Crear Plan de Tratamiento',
  },
  {
    path: 'tratamientos/avisos',
    canActivate: [authGuard, treatmentAccessGuard],
    loadComponent: () =>
      import(
        './features/medical-records/treatments/pages/treatment-alerts/treatment-alerts'
      ).then((m) => m.TreatmentAlerts),
    title: 'Hospital San Juan de Dios - Avisos de Tratamiento',
  },
  {
    path: 'tratamientos/:id/cronograma',
    canActivate: [authGuard, treatmentAccessGuard],
    loadComponent: () =>
      import(
        './features/medical-records/treatments/pages/treatment-schedule/treatment-schedule'
      ).then((m) => m.TreatmentSchedule),
    title: 'Hospital San Juan de Dios - Cronograma de Tratamiento',
  },
  {
    path: 'tratamientos/:id',
    canActivate: [authGuard, treatmentAccessGuard],
    loadComponent: () =>
      import(
        './features/medical-records/treatments/pages/treatment-detail/treatment-detail'
      ).then((m) => m.TreatmentDetail),
    title: 'Hospital San Juan de Dios - Detalle de Tratamiento',
  },
  {
    path: 'tratamientos',
    canActivate: [authGuard, treatmentAccessGuard],
    loadComponent: () =>
      import(
        './features/medical-records/treatments/pages/treatment-list/treatment-list'
      ).then((m) => m.TreatmentList),
    title: 'Hospital San Juan de Dios - Tratamientos Médicos',
  },
  {
    path: 'validar-receta/:codigo',
    loadComponent: () =>
      import('./features/medical-records/prescriptions/pages/prescription-public-validation/prescription-public-validation').then(
        (m) => m.PrescriptionPublicValidation,
      ),
    title: 'Hospital San Juan de Dios - Validar Receta',
  },

  // =========================================================================
  // 4. MÓDULOS CANÓNICOS SPRINT 2, 3 Y 4 (Placeholders Inicializados)
  // =========================================================================
  {
    path: 'comunicaciones',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/communications/communications').then((m) => m.Communications),
    title: 'Hospital San Juan de Dios - Comunicaciones',
  },
  {
    path: 'analitica',
    canActivate: [authGuard, reportsAccessGuard],
    loadComponent: () =>
      import('./features/analytics/reportes/pages/reports-page').then((m) => m.ReportsPage),
    title: 'Reportes clínicos y administrativos',
  },
  {
    path: 'ia-asistente',
    canActivate: [authGuard, permissionsGuard],
    data: { permissions: ['assistance:evaluate', 'assistance:read'] },
    loadComponent: () => import('./features/ai-assistant/ai-assistant').then((m) => m.AiAssistant),
    title: 'Hospital San Juan de Dios - Asistente IA',
  },

  // =========================================================================
  // CU15: Teleconsulta y Chat de Cita Médica
  // =========================================================================
  {
    path: 'teleconsulta',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/teleconsulta-paciente/teleconsulta-paciente').then((m) => m.TeleconsultaPacienteComponent),
    title: 'Hospital San Juan de Dios - Teleconsulta y Chat',
  },
  {
    path: 'notificaciones',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/communications/notificaciones/notificaciones-center.component').then(
        (m) => m.NotificacionesCenterComponent,
      ),
    title: 'Hospital San Juan de Dios - Notificaciones',
  },
  {
    path: 'mi-salud',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/medical-records/wearables/mi-salud-web/mi-salud-web.component').then(
        (m) => m.MiSaludWebComponent,
      ),
    title: 'Hospital San Juan de Dios - Mi Salud y Pulsera Wearable',
  },
  {
    path: 'citas/:id/teleconsulta',
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/teleconsulta-paciente/teleconsulta-paciente').then((m) => m.TeleconsultaPacienteComponent),
    title: 'Hospital San Juan de Dios - Teleconsulta y Chat',
  },

  // Fallback
  {
    path: '**',
    redirectTo: '',
  },
];
