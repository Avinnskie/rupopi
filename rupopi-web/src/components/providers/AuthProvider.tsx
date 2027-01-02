"use client";

import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from "react";
import {
  createUserWithEmailAndPassword,
  deleteUser,
  EmailAuthProvider,
  getRedirectResult,
  onAuthStateChanged,
  reauthenticateWithCredential,
  sendEmailVerification,
  sendPasswordResetEmail,
  signInWithEmailAndPassword,
  signInWithPopup,
  signInWithRedirect,
  signOut as fbSignOut,
  updatePassword,
  updateProfile as fbUpdateProfile,
  type User,
} from "firebase/auth";
import { doc, getDoc, setDoc, Timestamp } from "firebase/firestore";

import type { SubscriptionTier, UserProfileModel } from "@/data";
import {
  mapFirebaseAuthError,
  validateConfirmPassword,
  validateEmail,
  validateLoginPassword,
  validateName,
  validateSignUpPassword,
} from "@/lib/authValidators";
import {
  createGoogleProvider,
  getFirebaseAuth,
  getFirebaseDb,
} from "@/lib/firebase";

const GUEST_STORAGE_KEY = "rupopi_web_guest_mode_v1";

interface AuthContextValue {
  user: User | null;
  profile: UserProfileModel | null;
  isInitializing: boolean;
  isLoading: boolean;
  isGuestMode: boolean;
  isSignedInCloud: boolean;
  shouldShowAuthGate: boolean;
  needsOnboarding: boolean;
  displayName: string;
  emailLabel: string;
  syncStatusLabel: string;
  isEmailVerified: boolean;
  hasPasswordProvider: boolean;
  hasGoogleProvider: boolean;
  planTier: SubscriptionTier;
  errorMessage: string | null;
  infoMessage: string | null;
  clearMessages: () => void;
  continueAsGuest: () => void;
  exitGuestToAuth: () => void;
  signInWithGoogle: () => Promise<void>;
  signInWithEmail: (email: string, password: string) => Promise<void>;
  signUpWithEmail: (
    fullName: string,
    email: string,
    password: string,
    confirmPassword: string
  ) => Promise<void>;
  sendPasswordReset: (email: string) => Promise<boolean>;
  sendVerificationEmail: () => Promise<void>;
  refreshEmailVerification: () => Promise<boolean>;
  completeOnboarding: (params: {
    fullName: string;
    monthlyIncomeTarget: number;
    allowanceCycleDay: number;
  }) => Promise<boolean>;
  skipOnboarding: () => Promise<void>;
  updateProfile: (params: {
    fullName: string;
    monthlyIncomeTarget: number;
    allowanceCycleDay: number;
  }) => Promise<boolean>;
  changePassword: (params: {
    currentPassword: string;
    newPassword: string;
    confirmPassword: string;
  }) => Promise<boolean>;
  signOut: () => Promise<void>;
  deleteAccount: (params: {
    currentPassword?: string;
    onDeleteCloudData: () => Promise<void>;
  }) => Promise<boolean>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

function tsToIso(val: unknown): string | null {
  if (val instanceof Timestamp) return val.toDate().toISOString();
  if (typeof val === "string") return val;
  return null;
}

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [profile, setProfile] = useState<UserProfileModel | null>(null);
  const [isInitializing, setIsInitializing] = useState(true);
  const [isLoading, setIsLoading] = useState(false);
  const [isGuestMode, setIsGuestMode] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [infoMessage, setInfoMessage] = useState<string | null>(null);

  const loadOrCreateProfile = useCallback(async (u: User) => {
    const db = getFirebaseDb();
    const providerId = u.providerData.some((p) => p.providerId === "google.com")
      ? "google"
      : "password";
    const fallbackName =
      u.displayName?.trim() ||
      (u.email ? u.email.split("@")[0] : "Pengguna Rupopi");

    if (!db) {
      setProfile({
        uid: u.uid,
        fullName: fallbackName,
        email: u.email,
        photoUrl: u.photoURL,
        currency: "IDR",
        monthlyIncomeTarget: 0,
        allowanceCycleDay: 1,
        authProvider: providerId,
        planTier: "free",
        onboardingCompleted: true,
      });
      return;
    }

    try {
      const ref = doc(db, "users", u.uid);
      const snap = await getDoc(ref);
      const nowTs = Timestamp.now();

      if (snap.exists()) {
        const d = snap.data();
        const existingTier: SubscriptionTier =
          d.planTier === "pro" ? "pro" : "free";
        const parsed: UserProfileModel = {
          uid: u.uid,
          fullName: String(d.fullName || fallbackName),
          email: (d.email as string | null) ?? u.email,
          photoUrl: (d.photoUrl as string | null) ?? u.photoURL,
          currency: String(d.currency || "IDR"),
          monthlyIncomeTarget: Number(d.monthlyIncomeTarget ?? 0),
          allowanceCycleDay: Number(d.allowanceCycleDay ?? 1),
          authProvider: d.authProvider === "google" ? "google" : providerId,
          planTier: existingTier,
          onboardingCompleted: d.onboardingCompleted !== false,
          createdAt: tsToIso(d.createdAt),
          lastLoginAt: nowTs.toDate().toISOString(),
          updatedAt: nowTs.toDate().toISOString(),
        };
        setProfile(parsed);

        // Update lastLoginAt strictly respecting firestore.rules (never escalate planTier or mutate createdAt)
        const payload: Record<string, unknown> = {
          fullName: parsed.fullName.slice(0, 120),
          currency: parsed.currency,
          monthlyIncomeTarget: parsed.monthlyIncomeTarget,
          email: parsed.email ?? null,
          photoUrl: parsed.photoUrl ?? null,
          authProvider: parsed.authProvider,
          allowanceCycleDay: parsed.allowanceCycleDay,
          onboardingCompleted: parsed.onboardingCompleted,
          lastLoginAt: nowTs,
          updatedAt: nowTs,
        };
        if ("planTier" in d) {
          payload.planTier = existingTier;
        }
        if ("createdAt" in d) {
          payload.createdAt = d.createdAt;
        }
        await setDoc(ref, payload, { merge: true }).catch(() => {});
      } else {
        const created: UserProfileModel = {
          uid: u.uid,
          fullName: fallbackName.slice(0, 120),
          email: u.email ?? null,
          photoUrl: u.photoURL ?? null,
          currency: "IDR",
          monthlyIncomeTarget: 0,
          allowanceCycleDay: 1,
          authProvider: providerId,
          planTier: "free",
          onboardingCompleted: false,
          createdAt: nowTs.toDate().toISOString(),
          lastLoginAt: nowTs.toDate().toISOString(),
          updatedAt: nowTs.toDate().toISOString(),
        };
        setProfile(created);
        await setDoc(ref, {
          fullName: created.fullName,
          email: created.email,
          photoUrl: created.photoUrl,
          currency: "IDR",
          monthlyIncomeTarget: 0,
          allowanceCycleDay: 1,
          authProvider: providerId,
          planTier: "free",
          onboardingCompleted: false,
          createdAt: nowTs,
          lastLoginAt: nowTs,
          updatedAt: nowTs,
        }).catch(() => {});
      }
    } catch {
      setProfile({
        uid: u.uid,
        fullName: fallbackName,
        email: u.email,
        photoUrl: u.photoURL,
        currency: "IDR",
        monthlyIncomeTarget: 0,
        allowanceCycleDay: 1,
        authProvider: providerId,
        planTier: "free",
        onboardingCompleted: true,
      });
    }
  }, []);

  useEffect(() => {
    const guestTimer = window.setTimeout(() => {
      setIsGuestMode(window.localStorage.getItem(GUEST_STORAGE_KEY) === "1");
    }, 0);

    const auth = getFirebaseAuth();
    if (!auth) {
      const initTimer = window.setTimeout(() => setIsInitializing(false), 0);
      return () => {
        window.clearTimeout(guestTimer);
        window.clearTimeout(initTimer);
      };
    }

    // Resolve pending iOS PWA redirect sign-in if returning from Google OAuth
    getRedirectResult(auth).catch((err) => {
      if (err) setErrorMessage(mapFirebaseAuthError(err));
    });

    const unsub = onAuthStateChanged(auth, async (nextUser) => {
      window.clearTimeout(guestTimer);
      setUser(nextUser);
      if (nextUser) {
        setIsGuestMode(false);
        if (typeof window !== "undefined") {
          window.localStorage.removeItem(GUEST_STORAGE_KEY);
        }
        await loadOrCreateProfile(nextUser);
      } else {
        setProfile(null);
      }
      setIsInitializing(false);
    });

    return () => unsub();
  }, [loadOrCreateProfile]);

  const clearMessages = useCallback(() => {
    setErrorMessage(null);
    setInfoMessage(null);
  }, []);

  const continueAsGuest = useCallback(() => {
    clearMessages();
    setIsGuestMode(true);
    if (typeof window !== "undefined") {
      window.localStorage.setItem(GUEST_STORAGE_KEY, "1");
    }
  }, [clearMessages]);

  const exitGuestToAuth = useCallback(() => {
    clearMessages();
    setIsGuestMode(false);
    if (typeof window !== "undefined") {
      window.localStorage.removeItem(GUEST_STORAGE_KEY);
    }
  }, [clearMessages]);

  const signInWithGoogle = useCallback(async () => {
    const auth = getFirebaseAuth();
    if (!auth) return;
    clearMessages();
    setIsLoading(true);
    const provider = createGoogleProvider();
    try {
      // On iOS Standalone PWA, redirect is much more reliable than popups
      const isIosStandalone =
        typeof window !== "undefined" &&
        ((window.navigator as Navigator & { standalone?: boolean }).standalone ===
          true ||
          window.matchMedia("(display-mode: standalone)").matches) &&
        /iPad|iPhone|iPod/.test(window.navigator.userAgent);

      if (isIosStandalone) {
        await signInWithRedirect(auth, provider);
        return;
      }
      await signInWithPopup(auth, provider);
    } catch (err) {
      const code =
        typeof err === "object" && err !== null && "code" in err
          ? String((err as { code?: string }).code ?? "")
          : "";
      if (code === "auth/popup-blocked") {
        setInfoMessage("Mengalihkan ke halaman masuk Google...");
        await signInWithRedirect(auth, provider).catch((redirErr) => {
          setErrorMessage(mapFirebaseAuthError(redirErr));
        });
      } else {
        setErrorMessage(mapFirebaseAuthError(err));
      }
    } finally {
      setIsLoading(false);
    }
  }, [clearMessages]);

  const signInWithEmail = useCallback(
    async (email: string, password: string) => {
      const emailErr = validateEmail(email);
      const passErr = validateLoginPassword(password);
      if (emailErr || passErr) {
        setErrorMessage(emailErr ?? passErr);
        return;
      }
      const auth = getFirebaseAuth();
      if (!auth) return;
      clearMessages();
      setIsLoading(true);
      try {
        await signInWithEmailAndPassword(auth, email.trim(), password);
      } catch (err) {
        setErrorMessage(mapFirebaseAuthError(err));
      } finally {
        setIsLoading(false);
      }
    },
    [clearMessages]
  );

  const signUpWithEmail = useCallback(
    async (
      fullName: string,
      email: string,
      password: string,
      confirmPassword: string
    ) => {
      const err =
        validateName(fullName) ??
        validateEmail(email) ??
        validateSignUpPassword(password) ??
        validateConfirmPassword(password, confirmPassword);
      if (err) {
        setErrorMessage(err);
        return;
      }
      const auth = getFirebaseAuth();
      if (!auth) return;
      clearMessages();
      setIsLoading(true);
      try {
        const cred = await createUserWithEmailAndPassword(
          auth,
          email.trim(),
          password
        );
        await fbUpdateProfile(cred.user, { displayName: fullName.trim() });
        await sendEmailVerification(cred.user).catch(() => {});
        await loadOrCreateProfile(cred.user);
      } catch (e) {
        setErrorMessage(mapFirebaseAuthError(e));
      } finally {
        setIsLoading(false);
      }
    },
    [clearMessages, loadOrCreateProfile]
  );

  const sendPasswordReset = useCallback(
    async (email: string) => {
      const emailErr = validateEmail(email);
      if (emailErr) {
        setErrorMessage(emailErr);
        return false;
      }
      const auth = getFirebaseAuth();
      if (!auth) return false;
      clearMessages();
      setIsLoading(true);
      try {
        await sendPasswordResetEmail(auth, email.trim());
        setInfoMessage(
          `Tautan reset kata sandi dikirim ke ${email.trim()}. Cek kotak masuk atau folder spam.`
        );
        return true;
      } catch (e) {
        setErrorMessage(mapFirebaseAuthError(e));
        return false;
      } finally {
        setIsLoading(false);
      }
    },
    [clearMessages]
  );

  const sendVerificationEmail = useCallback(async () => {
    if (!user) return;
    clearMessages();
    setIsLoading(true);
    try {
      await sendEmailVerification(user);
      setInfoMessage("Email verifikasi dikirim ulang. Periksa kotak masuk Anda.");
    } catch (e) {
      setErrorMessage(mapFirebaseAuthError(e));
    } finally {
      setIsLoading(false);
    }
  }, [clearMessages, user]);

  const refreshEmailVerification = useCallback(async () => {
    if (!user) return false;
    setIsLoading(true);
    try {
      await user.reload();
      const auth = getFirebaseAuth();
      const refreshed = auth?.currentUser ?? user;
      setUser(refreshed);
      return refreshed.emailVerified;
    } catch {
      return false;
    } finally {
      setIsLoading(false);
    }
  }, [user]);

  const persistProfileFields = useCallback(
    async (updates: {
      fullName: string;
      monthlyIncomeTarget: number;
      allowanceCycleDay: number;
      onboardingCompleted: boolean;
    }): Promise<boolean> => {
      if (!user) return false;
      const db = getFirebaseDb();
      clearMessages();
      setIsLoading(true);
      try {
        const cleanName = (
          updates.fullName.trim() ||
          profile?.fullName ||
          user.displayName ||
          "Pengguna Rupopi"
        ).slice(0, 120);
        const safeCycle = Math.max(
          1,
          Math.min(31, Math.round(updates.allowanceCycleDay || 1))
        );
        const safeIncome = Math.max(0, updates.monthlyIncomeTarget || 0);
        const nowTs = Timestamp.now();

        if (user.displayName !== cleanName) {
          await fbUpdateProfile(user, { displayName: cleanName }).catch(() => {});
        }

        if (db) {
          const ref = doc(db, "users", user.uid);
          const snap = await getDoc(ref);
          const existing = snap.exists() ? snap.data() : {};
          const payload: Record<string, unknown> = {
            fullName: cleanName,
            currency: profile?.currency || "IDR",
            monthlyIncomeTarget: safeIncome,
            email: user.email ?? null,
            photoUrl: user.photoURL ?? null,
            authProvider: profile?.authProvider ?? "password",
            allowanceCycleDay: safeCycle,
            onboardingCompleted: updates.onboardingCompleted,
            updatedAt: nowTs,
            lastLoginAt: nowTs,
          };
          if ("planTier" in existing) {
            payload.planTier = existing.planTier;
          } else {
            payload.planTier = "free";
          }
          if ("createdAt" in existing) {
            payload.createdAt = existing.createdAt;
          } else {
            payload.createdAt = nowTs;
          }
          await setDoc(ref, payload, { merge: true });
        }

        setProfile((prev) => ({
          uid: user.uid,
          fullName: cleanName,
          email: user.email ?? prev?.email ?? null,
          photoUrl: user.photoURL ?? prev?.photoUrl ?? null,
          currency: prev?.currency ?? "IDR",
          monthlyIncomeTarget: safeIncome,
          allowanceCycleDay: safeCycle,
          authProvider: prev?.authProvider ?? "password",
          planTier: prev?.planTier ?? "free",
          onboardingCompleted: updates.onboardingCompleted,
          createdAt: prev?.createdAt ?? nowTs.toDate().toISOString(),
          lastLoginAt: nowTs.toDate().toISOString(),
          updatedAt: nowTs.toDate().toISOString(),
        }));
        return true;
      } catch (e) {
        setErrorMessage(mapFirebaseAuthError(e));
        return false;
      } finally {
        setIsLoading(false);
      }
    },
    [clearMessages, profile, user]
  );

  const completeOnboarding = useCallback(
    async (params: {
      fullName: string;
      monthlyIncomeTarget: number;
      allowanceCycleDay: number;
    }) => {
      return persistProfileFields({ ...params, onboardingCompleted: true });
    },
    [persistProfileFields]
  );

  const skipOnboarding = useCallback(async () => {
    await persistProfileFields({
      fullName: profile?.fullName ?? user?.displayName ?? "Pengguna Rupopi",
      monthlyIncomeTarget: profile?.monthlyIncomeTarget ?? 0,
      allowanceCycleDay: profile?.allowanceCycleDay ?? 1,
      onboardingCompleted: true,
    });
  }, [persistProfileFields, profile, user]);

  const updateProfile = useCallback(
    async (params: {
      fullName: string;
      monthlyIncomeTarget: number;
      allowanceCycleDay: number;
    }) => {
      const ok = await persistProfileFields({
        ...params,
        onboardingCompleted: true,
      });
      if (ok) setInfoMessage("Profil berhasil diperbarui.");
      return ok;
    },
    [persistProfileFields]
  );

  const changePassword = useCallback(
    async (params: {
      currentPassword: string;
      newPassword: string;
      confirmPassword: string;
    }) => {
      if (!user || !user.email) return false;
      const err =
        validateLoginPassword(params.currentPassword) ??
        validateSignUpPassword(params.newPassword) ??
        validateConfirmPassword(params.newPassword, params.confirmPassword);
      if (err) {
        setErrorMessage(err);
        return false;
      }
      clearMessages();
      setIsLoading(true);
      try {
        const cred = EmailAuthProvider.credential(
          user.email,
          params.currentPassword
        );
        await reauthenticateWithCredential(user, cred);
        await updatePassword(user, params.newPassword);
        setInfoMessage("Kata sandi berhasil diperbarui.");
        return true;
      } catch (e) {
        setErrorMessage(mapFirebaseAuthError(e));
        return false;
      } finally {
        setIsLoading(false);
      }
    },
    [clearMessages, user]
  );

  const signOut = useCallback(async () => {
    const auth = getFirebaseAuth();
    clearMessages();
    setIsLoading(true);
    try {
      if (auth) await fbSignOut(auth);
      setIsGuestMode(false);
      if (typeof window !== "undefined") {
        window.localStorage.removeItem(GUEST_STORAGE_KEY);
      }
    } finally {
      setIsLoading(false);
    }
  }, [clearMessages]);

  const deleteAccount = useCallback(
    async (params: {
      currentPassword?: string;
      onDeleteCloudData: () => Promise<void>;
    }) => {
      if (!user) return false;
      clearMessages();
      setIsLoading(true);
      try {
        const hasPass = user.providerData.some(
          (p) => p.providerId === "password"
        );
        if (hasPass && user.email && params.currentPassword) {
          const cred = EmailAuthProvider.credential(
            user.email,
            params.currentPassword
          );
          await reauthenticateWithCredential(user, cred);
        }
        await params.onDeleteCloudData();
        await deleteUser(user);
        setUser(null);
        setProfile(null);
        setIsGuestMode(false);
        return true;
      } catch (e) {
        setErrorMessage(mapFirebaseAuthError(e));
        return false;
      } finally {
        setIsLoading(false);
      }
    },
    [clearMessages, user]
  );

  const value = useMemo<AuthContextValue>(() => {
    const isSignedInCloud = user !== null;
    const hasPasswordProvider = Boolean(
      user?.providerData.some((p) => p.providerId === "password")
    );
    const hasGoogleProvider = Boolean(
      user?.providerData.some((p) => p.providerId === "google.com")
    );
    const displayName = isSignedInCloud
      ? profile?.fullName || user?.displayName || "Pengguna Rupopi"
      : "Mode Tamu";
    const emailLabel = isSignedInCloud
      ? user?.email || "Akun Cloud Rupopi"
      : "Data demo tersimpan lokal di browser";
    const syncStatusLabel = isSignedInCloud
      ? "Sinkronisasi Cloud Firestore Aktif"
      : "Mode Lokal (Belum Masuk Cloud)";

    return {
      user,
      profile,
      isInitializing,
      isLoading,
      isGuestMode,
      isSignedInCloud,
      shouldShowAuthGate: !isSignedInCloud && !isGuestMode,
      needsOnboarding:
        isSignedInCloud && profile !== null && !profile.onboardingCompleted,
      displayName,
      emailLabel,
      syncStatusLabel,
      isEmailVerified: Boolean(user?.emailVerified),
      hasPasswordProvider,
      hasGoogleProvider,
      planTier: profile?.planTier ?? "free",
      errorMessage,
      infoMessage,
      clearMessages,
      continueAsGuest,
      exitGuestToAuth,
      signInWithGoogle,
      signInWithEmail,
      signUpWithEmail,
      sendPasswordReset,
      sendVerificationEmail,
      refreshEmailVerification,
      completeOnboarding,
      skipOnboarding,
      updateProfile,
      changePassword,
      signOut,
      deleteAccount,
    };
  }, [
    user,
    profile,
    isInitializing,
    isLoading,
    isGuestMode,
    errorMessage,
    infoMessage,
    clearMessages,
    continueAsGuest,
    exitGuestToAuth,
    signInWithGoogle,
    signInWithEmail,
    signUpWithEmail,
    sendPasswordReset,
    sendVerificationEmail,
    refreshEmailVerification,
    completeOnboarding,
    skipOnboarding,
    updateProfile,
    changePassword,
    signOut,
    deleteAccount,
  ]);

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error("useAuth must be used inside AuthProvider");
  return ctx;
}
