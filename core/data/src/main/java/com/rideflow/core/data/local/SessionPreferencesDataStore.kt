package com.rideflow.core.data.local

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.rideflow.core.model.AuthSession
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import javax.inject.Inject
import javax.inject.Singleton

private val Context.sessionDataStore: DataStore<Preferences> by preferencesDataStore(name = "rideflow_session")

@Singleton
class SessionPreferencesDataStore @Inject constructor(
    @ApplicationContext private val context: Context
) {
    private object Keys {
        val USER_ID = stringPreferencesKey("user_id")
        val IS_AUTHENTICATED = booleanPreferencesKey("is_authenticated")
        val ONBOARDING_DONE = booleanPreferencesKey("onboarding_done")
        val AUTH_PROVIDER = stringPreferencesKey("auth_provider")
        val PUSH_ENABLED = booleanPreferencesKey("push_enabled")
        val LOCATION_ENABLED = booleanPreferencesKey("location_enabled")
        val LANGUAGE = stringPreferencesKey("language")
    }

    val sessionFlow: Flow<AuthSession> = context.sessionDataStore.data.map { prefs ->
        AuthSession(
            userId = prefs[Keys.USER_ID],
            isAuthenticated = prefs[Keys.IS_AUTHENTICATED] ?: false,
            hasCompletedOnboarding = prefs[Keys.ONBOARDING_DONE] ?: false,
            authProvider = prefs[Keys.AUTH_PROVIDER] ?: "email"
        )
    }

    suspend fun saveSession(session: AuthSession) {
        context.sessionDataStore.edit { prefs ->
            val uid = session.userId
            if (uid != null) prefs[Keys.USER_ID] = uid else prefs.remove(Keys.USER_ID)
            prefs[Keys.IS_AUTHENTICATED] = session.isAuthenticated
            prefs[Keys.ONBOARDING_DONE] = session.hasCompletedOnboarding
            prefs[Keys.AUTH_PROVIDER] = session.authProvider
        }
    }

    suspend fun setOnboardingDone() {
        context.sessionDataStore.edit { it[Keys.ONBOARDING_DONE] = true }
    }

    suspend fun clearSession() {
        context.sessionDataStore.edit { prefs ->
            prefs.remove(Keys.USER_ID)
            prefs[Keys.IS_AUTHENTICATED] = false
        }
    }

    val languageFlow: Flow<String> = context.sessionDataStore.data.map { it[Keys.LANGUAGE] ?: "English (US)" }

    suspend fun setLanguage(lang: String) {
        context.sessionDataStore.edit { it[Keys.LANGUAGE] = lang }
    }
}
