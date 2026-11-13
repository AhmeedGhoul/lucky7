import { SetMetadata } from '@nestjs/common';
import { Role } from '@prisma/client';

export const ROLES_KEY = 'roles';

/**
 * Restricts a route (or a whole controller) to the given roles.
 * Example: @Roles(Role.VP_FINANCE)
 * Without @Roles(), any logged-in user may call the route.
 */
export const Roles = (...roles: Role[]) => SetMetadata(ROLES_KEY, roles);

export const VIEWER_CAN_WRITE_KEY = 'viewerCanWrite';

/**
 * V15: a Viewer may call this write route (POST/PUT/PATCH/DELETE) because it changes no
 * financial data, e.g. signing out or loading a month from GIS to look at it.
 * Every other write is refused to viewers by RolesGuard.
 */
export const ViewerCanWrite = () => SetMetadata(VIEWER_CAN_WRITE_KEY, true);
